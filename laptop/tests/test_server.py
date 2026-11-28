from datetime import UTC, datetime, timedelta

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
