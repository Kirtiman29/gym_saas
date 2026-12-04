"""One-time repair for accounts created with the removed shared password."""
import secrets
from sqlalchemy import select
from app.core.security import hash_password, verify_password
from app.models import GymRole, GymUser, User
from app.services.auth import revoke_sessions
from app.services.audit import audit


def secure_legacy_staff(db, apply=False, user_ids=None):
    query = select(User).where(
        User.is_platform_admin.is_(False),
        User.id.in_(select(GymUser.user_id).where(GymUser.role.in_([GymRole.STAFF, GymRole.TRAINER]))),
    )
    if user_ids is not None:
        query = query.where(User.id.in_(user_ids))
    users = db.scalars(query.order_by(User.id).with_for_update().execution_options(populate_existing=True)).all()
    affected = 0
    for user in users:
        if not user.hashed_password.startswith('$argon2') or not verify_password('AurumClub123!', user.hashed_password):
            continue
        affected += 1
        if apply:
            user.hashed_password = hash_password(secrets.token_urlsafe(48))
            user.is_email_verified = False
            revoke_sessions(db, user.id)
            audit(db, 'staff.legacy_password_revoked', user.id)
    if apply:
        db.commit()
    return affected
