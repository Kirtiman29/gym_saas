import secrets
from datetime import timedelta

from fastapi import HTTPException
from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.security import (
    DUMMY_HASH, create_access_token, hash_password, new_token, token_digest,
    utcnow, verify_password,
)
from app.models import ActionToken, AuthSession, Gym, GymRole, GymUser, RefreshToken, User
from app.schemas.auth import RegisterRequest, TokenPair
from app.services import mail
from app.services.audit import audit


def unauthorized() -> HTTPException:
    return HTTPException(401, "Invalid or expired credentials", headers={"WWW-Authenticate": "Bearer"})


def locked_user(db: Session, user_id: int) -> User | None:
    return db.scalar(select(User).where(User.id == user_id).with_for_update().execution_options(populate_existing=True))


def issue_action(db: Session, user: User, purpose: str) -> int:
    now = utcnow()
    db.execute(update(ActionToken).where(
        ActionToken.user_id == user.id, ActionToken.purpose == purpose,
        ActionToken.consumed_at.is_(None),
    ).values(consumed_at=now))
    raw = new_token()
    minutes = settings.VERIFY_TOKEN_MINUTES if purpose == "verify_email" else settings.RESET_TOKEN_MINUTES
    db.add(ActionToken(
        user_id=user.id, purpose=purpose, token_hash=token_digest(raw),
        expires_at=now + timedelta(minutes=minutes),
    ))
    return mail.enqueue(db, user.email, purpose, raw).id


def register(db: Session, data: RegisterRequest) -> tuple[User, Gym]:
    if db.scalar(select(User.id).where(User.email == data.email)):
        raise HTTPException(409, "An account with this email already exists")
    user = User(full_name=data.full_name, email=data.email, hashed_password=hash_password(data.password.get_secret_value()))
    gym = Gym(**data.gym.model_dump())
    try:
        db.add_all([user, gym])
        db.flush()
        db.add(GymUser(user_id=user.id, gym_id=gym.id, role=GymRole.OWNER))
        message_id = issue_action(db, user, "verify_email")
        audit(db, "owner.registered", user.id, gym.id)
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "Registration conflicts with an existing account") from None
    mail.deliver_pending(db, [message_id])
    return user, gym


def token_pair(db: Session, user: User, session: AuthSession) -> TokenPair:
    raw = new_token()
    db.add(RefreshToken(
        session_id=session.id, token_hash=token_digest(raw), expires_at=session.expires_at,
    ))
    return TokenPair(
        access_token=create_access_token(user.id, session.id), refresh_token=raw,
        expires_in=settings.ACCESS_TOKEN_MINUTES * 60,
    )


def login(db: Session, email: str, password: str) -> TokenPair:
    user = db.scalar(select(User).where(User.email == email).with_for_update())
    valid = verify_password(password, user.hashed_password if user else DUMMY_HASH)
    if not user or not valid or not user.is_active:
        audit(db, "auth.login_failed", user.id if user else None)
        db.commit()
        raise unauthorized()
    session = AuthSession(
        id=secrets.token_hex(16), user_id=user.id,
        expires_at=utcnow() + timedelta(days=settings.REFRESH_TOKEN_DAYS),
    )
    db.add(session)
    db.flush()
    pair = token_pair(db, user, session)
    audit(db, "auth.login", user.id)
    db.commit()
    return pair


def refresh(db: Session, raw: str) -> TokenPair:
    token = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == token_digest(raw)))
    session = db.get(AuthSession, token.session_id) if token else None
    if not token or not session:
        raise unauthorized()
    # Every session mutation locks User first to serialize reset/logout/refresh.
    user = locked_user(db, session.user_id)
    session = db.scalar(select(AuthSession).where(AuthSession.id == session.id).with_for_update().execution_options(populate_existing=True))
    token = db.scalar(select(RefreshToken).where(RefreshToken.id == token.id).with_for_update().execution_options(populate_existing=True))
    now = utcnow()
    if not user or not user.is_active or not session or session.revoked_at or session.expires_at <= now or not token:
        raise unauthorized()
    if token.consumed_at is not None:
        session.revoked_at = now
        audit(db, "auth.refresh_reuse", user.id)
        db.commit()
        raise unauthorized()
    if token.expires_at <= now:
        raise unauthorized()
    token.consumed_at = now
    pair = token_pair(db, user, session)
    audit(db, "auth.refreshed", user.id)
    db.commit()
    return pair


def revoke_sessions(db: Session, user_id: int) -> None:
    db.execute(update(AuthSession).where(
        AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None),
    ).values(revoked_at=utcnow()))


def logout(db: Session, user_id: int, session_id: str, all_sessions: bool = False) -> None:
    locked_user(db, user_id)
    if all_sessions:
        revoke_sessions(db, user_id)
    else:
        db.execute(update(AuthSession).where(
            AuthSession.id == session_id, AuthSession.user_id == user_id,
        ).values(revoked_at=utcnow()))
    audit(db, "auth.logout_all" if all_sessions else "auth.logout", user_id)
    db.commit()


def request_action(db: Session, email: str, purpose: str) -> None:
    user = db.scalar(select(User).where(User.email == email).with_for_update())
    if user and user.is_active and (purpose != "verify_email" or not user.is_email_verified):
        message_id = issue_action(db, user, purpose)
        audit(db, "auth." + purpose + "_requested", user.id)
        db.commit()
        mail.deliver_pending(db, [message_id])
    else:
        db.commit()


def consume_action(db: Session, raw: str, purpose: str, new_password: str | None = None) -> None:
    invalid = HTTPException(400, "Invalid or expired token")
    token = db.scalar(select(ActionToken).where(
        ActionToken.token_hash == token_digest(raw), ActionToken.purpose == purpose,
    ))
    if not token:
        raise invalid
    user = locked_user(db, token.user_id)
    token = db.scalar(select(ActionToken).where(ActionToken.id == token.id).with_for_update().execution_options(populate_existing=True))
    if not user or not user.is_active or not token or token.consumed_at or token.expires_at <= utcnow():
        raise invalid
    token.consumed_at = utcnow()
    if purpose == "verify_email":
        user.is_email_verified = True
    else:
        user.hashed_password = hash_password(new_password)
        if purpose == "staff_setup":
            user.is_email_verified = True
        revoke_sessions(db, user.id)
        db.execute(update(ActionToken).where(
            ActionToken.user_id == user.id, ActionToken.purpose.in_(["reset_password", "staff_setup"]),
            ActionToken.consumed_at.is_(None),
        ).values(consumed_at=utcnow()))
    audit(db, "auth." + purpose + "_completed", user.id)
    db.commit()
