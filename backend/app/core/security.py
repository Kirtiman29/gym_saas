import hashlib
import secrets
from datetime import datetime, timedelta, timezone

import jwt
from pwdlib import PasswordHash
from pwdlib.exceptions import UnknownHashError

from app.core.config import settings

password_hasher = PasswordHash.recommended()
# A real Argon2 hash ensures nonexistent-account login still performs verification.
DUMMY_HASH = password_hasher.hash(secrets.token_urlsafe(32))


def utcnow() -> datetime:
    """Naive UTC for MySQL DATETIME; JWT claims use aware UTC."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


def hash_password(password: str) -> str:
    return password_hasher.hash(password)


def verify_password(password: str, hashed: str) -> bool:
    try:
        return password_hasher.verify(password, hashed)
    except (ValueError, UnknownHashError):
        # Malformed legacy hashes must never authenticate or expose hash data.
        return False


def new_token() -> str:
    return secrets.token_urlsafe(48)


def token_digest(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def create_access_token(user_id: int, session_id: str) -> str:
    now = datetime.now(timezone.utc)
    return jwt.encode({
        "sub": str(user_id), "sid": session_id, "type": "access",
        "iss": settings.JWT_ISSUER, "aud": settings.JWT_AUDIENCE,
        "iat": now, "nbf": now,
        "exp": now + timedelta(minutes=settings.ACCESS_TOKEN_MINUTES),
        "jti": secrets.token_hex(16),
    }, settings.JWT_SECRET.get_secret_value(), algorithm="HS256")


def decode_access_token(token: str) -> dict:
    claims = jwt.decode(
        token, settings.JWT_SECRET.get_secret_value(), algorithms=["HS256"],
        issuer=settings.JWT_ISSUER, audience=settings.JWT_AUDIENCE,
        options={"require": ["sub", "sid", "type", "iss", "aud", "exp", "iat", "nbf", "jti"]},
    )
    if claims["type"] != "access" or not isinstance(claims["sid"], str):
        raise jwt.InvalidTokenError("Invalid token type")
    if not claims["sub"].isdigit() or int(claims["sub"]) <= 0:
        raise jwt.InvalidTokenError("Invalid subject")
    return claims
