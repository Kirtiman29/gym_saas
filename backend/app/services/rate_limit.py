import hashlib
import hmac
import time
from datetime import datetime, timezone

from fastapi import HTTPException, Request
from sqlalchemy import delete, select
from sqlalchemy.dialects.mysql import insert
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.security import utcnow
from app.models import RateLimitBucket


def enforce_limit(db: Session, scope: str, identity: str, limit: int) -> None:
    """Atomic MySQL fixed-window limits shared by every API worker."""
    now = int(time.time())
    window = now // settings.RATE_LIMIT_SECONDS
    end = (window + 1) * settings.RATE_LIMIT_SECONDS
    key = hmac.new(
        settings.JWT_SECRET.get_secret_value().encode(),
        f"{scope}:{identity}:{window}".encode(), hashlib.sha256,
    ).hexdigest()
    db.execute(delete(RateLimitBucket).where(RateLimitBucket.expires_at < utcnow()))
    statement = insert(RateLimitBucket).values(
        id=key, hits=1, expires_at=datetime.fromtimestamp(end, timezone.utc).replace(tzinfo=None),
    )
    db.execute(statement.on_duplicate_key_update(hits=RateLimitBucket.hits + 1))
    hits = db.scalar(select(RateLimitBucket.hits).where(RateLimitBucket.id == key))
    db.commit()
    if hits > limit:
        raise HTTPException(429, "Too many requests. Try again later.", headers={"Retry-After": str(end - now)})


def account_limit(db: Session, scope: str, email: str) -> None:
    enforce_limit(db, "account:" + scope, email.lower(), settings.ACCOUNT_RATE_LIMIT)


def request_limit(request: Request, db: Session) -> None:
    ip = request.client.host if request.client else "unknown"
    enforce_limit(db, "auth:" + request.url.path, ip, settings.AUTH_RATE_LIMIT)
