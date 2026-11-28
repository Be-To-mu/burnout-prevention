from dataclasses import dataclass, field
from datetime import UTC, datetime
from functools import lru_cache
from os import environ
from pathlib import Path
from typing import Literal
from urllib.parse import quote

import httpx
import jwt
from dotenv import dotenv_values


PushKind = Literal["spike", "endEvent", "calm"]
Profile = Literal["walker", "moviePerson"]

_ALERTS: dict[PushKind, tuple[str, str]] = {
    "spike": ("Stress spike detected", "Tap to see what to protect"),
    "endEvent": ("How stressful was that?", "Tap to check in"),
    "calm": ("Back to normal", "Your heart rate has settled"),
}
_ENV_PATH = Path(__file__).with_name(".env")


class PushError(Exception):
    """An APNs failure safe to show in the controller."""


def timestamp(now: datetime) -> str:
    return now.astimezone(UTC).isoformat(timespec="seconds").replace("+00:00", "Z")


def build_payload(kind: PushKind, hr: float, profile: Profile, now: datetime) -> dict:
    title, body = _ALERTS[kind]
    return {
        "aps": {"alert": {"title": title, "body": body}, "mutable-content": 1, "sound": "default"},
        "kind": kind,
        "hr": hr,
        "at": timestamp(now),
        "profile": profile,
    }


@dataclass
class _Token:
    value: str = field(default="", repr=False)
    issued_at: int = 0


@lru_cache(maxsize=1)
def _token_cache(key_pem: str | bytes, key_id: str, team_id: str) -> _Token:
    return _Token()


def make_jwt(key_pem: str | bytes, key_id: str, team_id: str, now: datetime) -> str:
    cached = _token_cache(key_pem, key_id, team_id)
    issued = int(now.timestamp())
    if not cached.value or not 0 <= issued - cached.issued_at < 50 * 60:
        cached.value = jwt.encode({"iss": team_id, "iat": issued}, key_pem, algorithm="ES256", headers={"kid": key_id})
        cached.issued_at = issued
    return cached.value


@dataclass(frozen=True)
class _Config:
    key_pem: bytes = field(repr=False)
    key_id: str
    team_id: str
    topic: str
    host: str


@lru_cache(maxsize=1)
def _config() -> _Config:
    settings = {**dotenv_values(_ENV_PATH), **environ}
    try:
        host = settings.get("APNS_HOST") or "api.sandbox.push.apple.com"
        if host not in {"api.sandbox.push.apple.com", "api.push.apple.com"}:
            raise PushError("APNs host must be an Apple push endpoint.")
        key_path = settings.get("APNS_KEY_PATH")
        key_id = settings.get("APNS_KEY_ID")
        team_id = settings.get("APNS_TEAM_ID")
        if not key_path or not key_id or not team_id:
            raise PushError("APNs credentials are unavailable.")
        return _Config(
            key_pem=Path(key_path).expanduser().read_bytes(),
            key_id=key_id,
            team_id=team_id,
            topic=settings.get("APNS_TOPIC") or "com.betomu.burnout",
            host=host,
        )
    except OSError:
        raise PushError("APNs credentials are unavailable.") from None


async def send(token: str, payload: dict) -> int:
    config = _config()
    try:
        provider_token = make_jwt(config.key_pem, config.key_id, config.team_id, datetime.now(UTC))
    except (jwt.PyJWTError, ValueError):
        raise PushError("Could not sign the APNs request.") from None
    headers = {
        "authorization": f"bearer {provider_token}",
        "apns-topic": config.topic,
        "apns-push-type": "alert",
        "apns-priority": "10",
    }
    try:
        async with httpx.AsyncClient(http2=True, timeout=10) as client:
            response = await client.post(
                f"https://{config.host}/3/device/{quote(token, safe='')}",
                headers=headers,
                json=payload,
            )
    except httpx.HTTPError:
        raise PushError("Could not reach APNs.") from None
    return response.status_code
