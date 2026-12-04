from dataclasses import dataclass
from typing import Annotated

import jwt
from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import decode_access_token, utcnow
from app.db.session import get_db
from app.models import AuthSession, Gym, GymRole, GymStatus, GymUser, User
from app.services.audit import audit
from app.services.auth import unauthorized
from app.services.rate_limit import request_limit

Database = Annotated[Session, Depends(get_db)]
bearer = HTTPBearer(auto_error=False)


@dataclass
class AuthContext:
    user: User
    session: AuthSession


def get_auth(db: Database, credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)]) -> AuthContext:
    if not credentials:
        raise unauthorized()
    try:
        claims = decode_access_token(credentials.credentials)
    except (jwt.InvalidTokenError, ValueError, TypeError, KeyError):
        raise unauthorized() from None
    session = db.get(AuthSession, claims["sid"])
    user = db.get(User, int(claims["sub"]))
    if (not session or not user or session.user_id != user.id or not user.is_active
            or session.revoked_at is not None or session.expires_at <= utcnow()):
        raise unauthorized()
    return AuthContext(user, session)


CurrentAuth = Annotated[AuthContext, Depends(get_auth)]


def verified_user(auth: CurrentAuth) -> User:
    if not auth.user.is_email_verified:
        raise HTTPException(403, "Verify your email before accessing gyms")
    return auth.user


VerifiedUser = Annotated[User, Depends(verified_user)]


def rate_limit(request: Request, db: Database) -> None:
    request_limit(request, db)


def gym_access(gym_id: int, user: VerifiedUser, db: Database) -> GymUser:
    membership = db.scalar(select(GymUser).join(Gym).where(
        GymUser.gym_id == gym_id, GymUser.user_id == user.id, GymUser.is_active.is_(True),
    ))
    if not membership:
        audit(db, "access.gym_denied", user.id)
        db.commit()
        raise HTTPException(404, "Gym not found")
    if membership.gym.status != GymStatus.ACTIVE:
        raise HTTPException(403, "Gym is inactive or suspended")
    return membership


GymAccess = Annotated[GymUser, Depends(gym_access)]


def require_roles(*roles: GymRole):
    def check(membership: GymAccess, db: Database) -> GymUser:
        if membership.role not in roles:
            audit(db, "access.role_denied", membership.user_id, membership.gym_id)
            db.commit()
            raise HTTPException(403, "Insufficient gym permissions")
        return membership
    return check


OwnerAccess = Annotated[GymUser, Depends(require_roles(GymRole.OWNER))]
StaffOrOwnerAccess = Annotated[GymUser, Depends(require_roles(GymRole.OWNER, GymRole.STAFF))]


def platform_admin(user: VerifiedUser, db: Database) -> User:
    if not user.is_platform_admin:
        audit(db, "access.admin_denied", user.id)
        db.commit()
        raise HTTPException(403, "Platform admin access required")
    return user


PlatformAdmin = Annotated[User, Depends(platform_admin)]
