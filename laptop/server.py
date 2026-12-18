import asyncio
from collections.abc import Awaitable, Callable
from dataclasses import dataclass, field
from datetime import UTC, datetime
from pathlib import Path
from typing import Annotated, Literal
from uuid import UUID, uuid4

from fastapi import FastAPI, HTTPException, Request, Response
from fastapi.responses import FileResponse
from pydantic import AwareDatetime, BaseModel, Field, StringConstraints

import apns


_PAGE = Path(__file__).with_name("static") / "index.html"
_Sender = Callable[[str, dict], Awaitable[int]]
_CalendarCommand = Literal["reviewCalendarMove", "confirmCalendarMove"]
_CommandName = Literal["loadSamples", "reset", "setProfile", _CalendarCommand]
_CALENDAR_COMMANDS = {"reviewCalendarMove", "confirmCalendarMove"}
_LOOPBACK = {"localhost", "127.0.0.1", "::1"}


class Registration(BaseModel):
    token: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=512)]


class CalendarTarget(BaseModel):
    title: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1)]
    start: AwareDatetime


class CalendarProposal(BaseModel):
    id: UUID
    title: str
    neighbour: str
    calendarName: str | None = None
    start: AwareDatetime
    end: AwareDatetime
    proposedStart: AwareDatetime
    proposedEnd: AwareDatetime
    timeZone: str
    organiserEmail: str | None = None


class CalendarReply(BaseModel):
    proposal: CalendarProposal | None = None
    message: str | None = None
    moved: bool = False


class Acknowledgement(BaseModel):
    id: int = Field(gt=0)
    calendar: CalendarReply | None = None
    failed: bool = False


class Command(BaseModel):
    id: int
    name: _CommandName
    arg: str | None = None


class CalendarReviewCommand(Command):
    target: CalendarTarget


@dataclass
class _State:
    at: datetime
    profile: apns.Profile = "walker"
    stress: Literal["calm", "spike"] = "calm"
    hr: float = 68
    spike: tuple[datetime, float, apns.Profile] | None = None
    reading: bool = False
    check_in: dict | None = None
    token: str | None = field(default=None, repr=False)
    commands: dict[int, Command] = field(default_factory=dict)
    calendar_replies: dict[int, asyncio.Future[CalendarReply]] = field(default_factory=dict)
    next_id: int = 1
    failed_command: str | None = None

    def enqueue(self, name: _CommandName, arg: str | None = None, target: CalendarTarget | None = None) -> Command:
        if target is None:
            command = Command(id=self.next_id, name=name, arg=arg)
        else:
            command = CalendarReviewCommand(id=self.next_id, name=name, arg=arg, target=target)
        self.commands[command.id] = command
        self.next_id += 1
        return command


def create_app(
    sender: _Sender = apns.send,
    now: Callable[[], datetime] = lambda: datetime.now(UTC),
) -> FastAPI:
    app = FastAPI(title="Doula controller")
    state = _State(at=now())

    def is_local_controller(request: Request) -> bool:
        origin = request.headers.get("origin")
        return (request.client is not None and request.client.host in _LOOPBACK and request.url.hostname in _LOOPBACK
                and (origin is None or origin == str(request.base_url).rstrip("/")))

    @app.get("/", include_in_schema=False)
    async def page():
        return FileResponse(_PAGE)

    @app.post("/register", status_code=204)
    async def register(registration: Registration):
        state.token = registration.token
        return Response(status_code=204)

    @app.get("/state")
    async def get_state(request: Request, calendar_moves: bool = False, browser: bool = False):
        response = {
            "stress": state.stress,
            "hr": state.hr,
            "profile": state.profile,
            "at": apns.timestamp(state.at),
            "commands": [command for command in state.commands.values()
                         if calendar_moves or command.name not in _CALENDAR_COMMANDS],
        }
        if state.check_in:
            response["checkIn"] = state.check_in
        if state.reading:
            response["reading"] = True
        if browser:
            response["failedCommand"] = state.failed_command
            response["canReviewCalendarMove"] = is_local_controller(request)
        return response

    @app.post("/ack", status_code=204)
    async def acknowledge(request: Acknowledgement):
        if pending := state.calendar_replies.get(request.id):
            if request.calendar is None or pending.done():
                return Response(status_code=204)
            pending.set_result(request.calendar)
        command = state.commands.pop(request.id, None)
        if command and command.name not in _CALENDAR_COMMANDS:
            state.failed_command = command.name if request.failed else None
        return Response(status_code=204)

    async def calendar_command(request: Request, name: _CalendarCommand, proposal_id: UUID,
                               target: CalendarTarget | None = None) -> CalendarReply:
        if not is_local_controller(request):
            raise HTTPException(403, "Open the controller at localhost to change the calendar.")
        if state.calendar_replies:
            raise HTTPException(409, "A calendar request is already waiting for the iPhone.")

        command = state.enqueue(name, str(proposal_id), target)
        reply = asyncio.get_running_loop().create_future()
        state.calendar_replies[command.id] = reply
        try:
            result = await asyncio.wait_for(reply, timeout=12)
            if proposal := result.proposal:
                if proposal.id != proposal_id or (target and (proposal.title.strip(), proposal.start) != (target.title, target.start)):
                    raise HTTPException(409, "Doula replied with a different event. Review the move on the updated iPhone app.")
            return result
        except TimeoutError:
            message = ("Open the updated Doula app on your connected iPhone and leave it open." if name == "reviewCalendarMove"
                       else "The iPhone hasn’t confirmed the move. Check Calendar before retrying.")
            raise HTTPException(504, message) from None
        finally:
            state.calendar_replies.pop(command.id, None)
            state.commands.pop(command.id, None)

    @app.post("/control/review_calendar_move")
    async def review_calendar_move(request: Request, target: CalendarTarget | None = None):
        return await calendar_command(request, "reviewCalendarMove", uuid4(), target)

    @app.post("/control/confirm_calendar_move/{proposal_id}")
    async def confirm_calendar_move(request: Request, proposal_id: UUID):
        return await calendar_command(request, "confirmCalendarMove", proposal_id)

    async def push(kind: apns.PushKind, at: datetime, hr: float, profile: apns.Profile):
        if state.token is None:
            return {"apnsStatus": None, "message": "No iPhone registered."}
        payload = apns.build_payload(kind, hr, profile, at)
        if kind == "calm" and state.spike and state.spike[2] == profile:
            payload.update(spikeAt=apns.timestamp(state.spike[0]), spikeHR=state.spike[1])
        try:
            status = await sender(state.token, payload)
        except apns.PushError as error:
            return {"apnsStatus": None, "message": str(error)}
        return {"apnsStatus": status}

    @app.post("/control/spike")
    async def spike():
        state.at = now()
        state.reading = True
        state.stress = "spike"
        state.hr = 104
        state.check_in = None
        state.spike = (state.at, state.hr, state.profile)
        return await push("spike", *state.spike)

    @app.post("/control/end_event")
    async def end_event():
        original = state.spike or (now(), state.hr, state.profile)
        state.spike = None
        state.check_in = None
        result = await push("endEvent", *original)
        if result["apnsStatus"] != 200 and state.spike is None and original[2] == state.profile:
            state.check_in = {"id": str(uuid4()), "at": apns.timestamp(original[0]),
                              "hr": original[1], "profile": original[2]}
            result["fallback"] = True
        return result

    def set_calm():
        state.at = now()
        state.reading = False
        state.stress = "calm"
        state.hr = 68

    @app.post("/control/calm")
    async def calm():
        set_calm()
        state.reading = True
        return await push("calm", state.at, state.hr, state.profile)

    @app.post("/control/load_samples")
    async def load_samples():
        return state.enqueue("loadSamples")

    @app.post("/control/reset")
    async def reset():
        state.spike = None
        state.check_in = None
        set_calm()
        return state.enqueue("reset")

    @app.post("/control/profile/{profile}")
    async def set_profile(profile: apns.Profile):
        if state.profile != profile:
            state.check_in = None
            set_calm()
        state.profile = profile
        return state.enqueue("setProfile", profile)

    return app


app = create_app()
