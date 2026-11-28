from datetime import UTC, datetime, timedelta

import jwt
import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec

import apns
from apns import build_payload, make_jwt


NOW = datetime(2026, 11, 28, 14, 5, tzinfo=UTC)


def test_payload_spike_shape():
    assert build_payload("spike", 104, "walker", NOW) == {
        "aps": {
            "alert": {"title": "Stress spike detected", "body": "Tap to see what to protect"},
            "mutable-content": 1,
            "sound": "default",
        },
        "kind": "spike",
        "hr": 104,
        "at": "2026-11-28T14:05:00Z",
        "profile": "walker",
    }


def test_jwt_header_has_kid_and_es256():
    key = ec.generate_private_key(ec.SECP256R1())
    pem = key.private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    token = make_jwt(pem, "KEY123", "TEAM123", NOW)
    assert jwt.get_unverified_header(token) == {"alg": "ES256", "kid": "KEY123", "typ": "JWT"}
    assert jwt.decode(token, key.public_key(), algorithms=["ES256"], options={"verify_iat": False}) == {
        "iss": "TEAM123",
        "iat": int(NOW.timestamp()),
    }

    assert make_jwt(pem, "KEY123", "TEAM123", NOW + timedelta(minutes=49)) == token
    assert make_jwt(pem, "KEY123", "TEAM123", NOW + timedelta(minutes=50)) != token


def test_reads_dotenv_but_prefers_exported_settings(tmp_path, monkeypatch):
    apns._config.cache_clear()
    key_path = tmp_path / "AuthKey.p8"
    key_path.write_bytes(b"test key")
    env_path = tmp_path / ".env"
    env_path.write_text(
        f"APNS_KEY_PATH={key_path}\nAPNS_KEY_ID=FILEKEY\nAPNS_TEAM_ID=FILETEAM\n"
    )
    monkeypatch.setattr(apns, "_ENV_PATH", env_path, raising=False)
    for name in ("APNS_KEY_PATH", "APNS_TEAM_ID", "APNS_HOST", "APNS_TOPIC"):
        monkeypatch.delenv(name, raising=False)
    monkeypatch.setenv("APNS_KEY_ID", "EXPORTEDKEY")
    try:
        config = apns._config()
        assert config.key_pem == b"test key"
        assert config.key_id == "EXPORTEDKEY"
        assert config.team_id == "FILETEAM"
        assert config.topic == "com.health.doula"
        assert config.host == "api.sandbox.push.apple.com"
    finally:
        apns._config.cache_clear()
