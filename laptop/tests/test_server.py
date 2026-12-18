import asyncio
from datetime import UTC, datetime, timedelta

import httpx
import pytest
from fastapi.testclient import TestClient

from server import create_app


NOW = datetime(2026, 11, 28, 14, 5, tzinfo=UTC)


@pytest.fixture
def controller():
    expected_time = [NOW]
    sent = []

    async def fake_send(token, payload):
        sent.append((token, payload))
        return 200

    app = create_app(sender=fake_send, now=lambda: expected_time[0])
    with TestClient(app) as client:
        yield client, sent, expected_time


@pytest.mark.parametrize("explicit_target", [False, True])
def test_calendar_review_and_confirm_wait_for_the_iphone(explicit_target):
    async def run():
        transport = httpx.ASGITransport(app=create_app())
        async with httpx.AsyncClient(transport=transport, base_url="http://localhost") as client:
            assert (await client.get("/state?browser=true")).json()["canReviewCalendarMove"] is True
            cross_origin = await client.post("/control/review_calendar_move", headers={"Origin": "http://other.test"})
            assert cross_origin.status_code == 403

            async def next_command():
                while True:
                    state = (await client.get("/state?calendar_moves=true")).json()
                    if state["commands"]:
                        return state["commands"][0]
                    await asyncio.sleep(0)

            target = {"title": "Client demo", "start": "2026-12-04T14:00:00Z"}
            options = {"json": target} if explicit_target else {}
            review = asyncio.create_task(client.post("/control/review_calendar_move", **options))
            command = await asyncio.wait_for(next_command(), timeout=2)
            assert command["name"] == "reviewCalendarMove"
            assert command.get("target") == (target if explicit_target else None)
            assert (await client.get("/state")).json()["commands"] == []
            assert not review.done()

            proposal = {
                "id": command["arg"], "title": " Client demo", "neighbour": "Client demo", "calendarName": "Demo", "start": target["start"],
                "end": "2026-12-04T15:00:00Z", "proposedStart": "2026-12-04T14:30:00Z",
                "proposedEnd": "2026-12-04T15:30:00Z", "timeZone": "Europe/London", "organiserEmail": None,
            }
            ack = await client.post("/ack", json={"id": command["id"], "calendar": {"proposal": proposal}})
            assert ack.status_code == 204
            assert (await review).json()["proposal"] == proposal
            assert (await client.get("/state?calendar_moves=true")).json()["commands"] == []

            confirm = asyncio.create_task(client.post(f"/control/confirm_calendar_move/{proposal['id']}"))
            command = await asyncio.wait_for(next_command(), timeout=2)
            assert command["name"] == "confirmCalendarMove"
            assert command["arg"] == proposal["id"]
            assert not confirm.done()
            ack = await client.post("/ack", json={"id": command["id"], "calendar": {"moved": True}})
            assert ack.status_code == 204
            assert (await confirm).json()["moved"] is True

    asyncio.run(run())


def test_register_then_state(controller):
    client, _, _ = controller
    assert client.post("/register", json={"token": "test-token"}).status_code == 204
    assert client.get("/state").json() == {
        "stress": "calm",
        "hr": 68,
        "profile": "walker",
        "at": "2026-11-28T14:05:00Z",
        "commands": [],
    }


def test_commands_queue_and_ack(controller):
    client, _, _ = controller
    assert client.post("/control/profile/moviePerson").status_code == 200
    assert client.post("/control/load_samples").status_code == 200
    assert client.post("/control/reset").status_code == 200
    state = client.get("/state").json()
    assert state["profile"] == "moviePerson"
    assert state["commands"] == [
        {"id": 1, "name": "setProfile", "arg": "moviePerson"},
        {"id": 2, "name": "loadSamples", "arg": None},
        {"id": 3, "name": "reset", "arg": None},
    ]
    assert client.post("/ack", json={"id": 1}).status_code == 204
    assert client.post("/ack", json={"id": 1}).status_code == 204
    assert client.get("/state").json()["commands"] == state["commands"][1:]


def test_spike_sets_state_and_calls_sender(controller):
    client, sent, _ = controller
    client.post("/register", json={"token": "test-token"})
    assert client.post("/control/spike").json()["apnsStatus"] == 200
    state = client.get("/state").json()
    assert state["stress"] == "spike"
    assert state["hr"] == 104
    token, payload = sent[0]
    assert token == "test-token"
    assert payload["kind"] == "spike"
    assert payload["hr"] == state["hr"]
    assert payload["at"] == state["at"]


def test_end_event_uses_spike_time(controller):
    client, sent, now = controller
    client.post("/register", json={"token": "test-token"})
    client.post("/control/spike")
    now[0] += timedelta(minutes=45)
    client.post("/control/end_event")
    assert sent[-1][1]["kind"] == "endEvent"
    assert sent[-1][1]["at"] == sent[0][1]["at"]
    client.post("/control/calm")
    assert client.get("/state").json()["hr"] == 68
    assert sent[-1][1]["aps"]["alert"]["title"] == "Back to normal"


def test_unregistered_demo_still_updates_state(controller):
    client, sent, _ = controller
    assert client.post("/control/spike").json()["apnsStatus"] is None
    assert client.get("/state").json()["stress"] == "spike"
    assert sent == []


def test_end_event_preserves_spike_after_calm_and_profile_change(controller):
    client, sent, clock = controller
    client.post("/register", json={"token": "test-token"})
    client.post("/control/spike")
    spike = sent[-1][1]
    clock[0] += timedelta(minutes=45)
    client.post("/control/calm")
    client.post("/control/profile/moviePerson")
    client.post("/control/end_event")
    for key in ("at", "hr", "profile"):
        assert sent[-1][1][key] == spike[key]
    client.post("/control/reset")
    client.post("/control/end_event")
    assert sent[-1][1]["at"] != spike["at"]


def test_failed_command_visible_until_successful_retry(controller):
    client, _, _ = controller
    cmd = client.post("/control/load_samples").json()
    client.post("/ack", json={"id": cmd["id"], "failed": True})
    state = client.get("/state?browser=true").json()
    assert state["failedCommand"] == "loadSamples"
    assert not state["commands"]
    retry = client.post("/control/load_samples").json()
    client.post("/ack", json={"id": retry["id"]})
    assert client.get("/state?browser=true").json()["failedCommand"] is None


def test_idle_and_reset_are_not_synthetic_calm_readings(controller):
    client, _, _ = controller
    assert not client.get("/state").json().get("reading")
    client.post("/control/calm")
    assert client.get("/state").json()["reading"]
    client.post("/control/reset")
    assert not client.get("/state").json().get("reading")


def test_end_event_has_foreground_fallback_only_if_push_fails(controller):
    client, _, clock = controller
    client.post("/control/spike")
    clock[0] += timedelta(minutes=30)
    client.post("/control/calm")
    assert client.post("/control/end_event").json()["fallback"]
    question = client.get("/state").json()["checkIn"]
    assert question["hr"] == 104 and question["at"] == "2026-11-28T14:05:00Z"
    assert client.get("/state").json()["checkIn"] == question
    client.post("/control/reset")
    assert "checkIn" not in client.get("/state").json()
    client.post("/register", json={"token": "test-token"})
    client.post("/control/spike")
    assert client.post("/control/end_event").json()["apnsStatus"] == 200
    assert "checkIn" not in client.get("/state").json()


def test_calm_carries_original_spike_for_context_free_check_in(controller):
    client, sent, clock = controller
    client.post("/register", json={"token": "test-token"})
    client.post("/control/spike")
    clock[0] += timedelta(minutes=10)
    client.post("/control/calm")
    assert sent[-1][1]["spikeAt"] == sent[0][1]["at"]
    assert sent[-1][1]["spikeHR"] == 104
    assert sent[-1][1]["hr"] == 68
