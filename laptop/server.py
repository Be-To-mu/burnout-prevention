from collections.abc import Awaitable, Callable
from dataclasses import dataclass, field
from datetime import UTC, datetime
from pathlib import Path
from typing import Annotated, Literal

from fastapi import FastAPI, Response
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field, StringConstraints

import apns


_PAGE = Path(__file__).with_name("static") / "index.html"
_Sender = Callable[[str, dict], Awaitable[int]]
_CommandName = Literal["loadSamples", "reset", "setProfile"]


class Registration(BaseModel):
    token: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=512)]


class Acknowledgement(BaseModel):
    id: int = Field(gt=0)


class Command(BaseModel):
    id: int
    name: _CommandName
    arg: str | None = None


@dataclass
class _State:
    at: datetime
    profile: apns.Profile = "walker"
    stress: Literal["calm", "spike"] = "calm"
    hr: float = 68
    spike_at: datetime | None = None
    token: str | None = field(default=None, repr=False)
    commands: dict[int, Command] = field(default_factory=dict)
    next_id: int = 1

    def enqueue(self, name: _CommandName, arg: str | None = None) -> Command:
        command = Command(id=self.next_id, name=name, arg=arg)
        self.commands[command.id] = command
        self.next_id += 1
        return command


def create_app(
    sender: _Sender = apns.send,
    now: Callable[[], datetime] = lambda: datetime.now(UTC),
) -> FastAPI:
    app = FastAPI(title="Burnout controller")
    state = _State(at=now())

    @app.get("/", include_in_schema=False)
    async def page():
        return FileResponse(_PAGE)

    @app.post("/register", status_code=204)
    async def register(registration: Registration):
        state.token = registration.token
        return Response(status_code=204)

    @app.get("/state")
    async def get_state():
        return {
            "stress": state.stress,
            "hr": state.hr,
            "profile": state.profile,
            "at": apns.timestamp(state.at),
            "commands": list(state.commands.values()),
        }

    @app.post("/ack", status_code=204)
    async def acknowledge(request: Acknowledgement):
        state.commands.pop(request.id, None)
        return Response(status_code=204)

    async def push(kind: apns.PushKind, at: datetime):
        if state.token is None:
            return {"apnsStatus": None, "message": "No iPhone registered."}
        payload = apns.build_payload(kind, state.hr, state.profile, at)
        try:
            status = await sender(state.token, payload)
        except apns.PushError as error:
            return {"apnsStatus": None, "message": str(error)}
        return {"apnsStatus": status}

    @app.post("/control/spike")
    async def spike():
        state.at = now()
        state.spike_at = state.at
        state.stress = "spike"
        state.hr = 104
        return await push("spike", state.at)

    @app.post("/control/end_event")
    async def end_event():
        return await push("endEvent", state.spike_at or now())

    def set_calm():
        state.at = now()
        state.spike_at = None
        state.stress = "calm"
        state.hr = 68

    @app.post("/control/calm")
    async def calm():
        set_calm()
        return await push("calm", state.at)

    @app.post("/control/load_samples")
    async def load_samples():
        return state.enqueue("loadSamples")

    @app.post("/control/reset")
    async def reset():
        set_calm()
        return state.enqueue("reset")

    @app.post("/control/profile/{profile}")
    async def set_profile(profile: apns.Profile):
        state.profile = profile
        return state.enqueue("setProfile", profile)

    return app


app = create_app()
