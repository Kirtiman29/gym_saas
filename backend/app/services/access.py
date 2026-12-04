"""Explicit row scopes shared by member-facing read APIs."""
from fastapi import HTTPException
from sqlalchemy import and_, select

from app.models import GymRole, GymUser, Member, User


def member_scope(actor, model=Member):
    condition = Member.gym_id == actor.gym_id
    if actor.role == GymRole.MEMBER:
        condition = and_(condition, Member.user_id == actor.user_id)
    elif actor.role == GymRole.TRAINER:
        condition = and_(condition, Member.assigned_trainer_id == actor.user_id)
    if model is Member:
        return condition
    return and_(model.gym_id == actor.gym_id, model.member_id.in_(
        select(Member.id).where(condition).correlate(None)
    ))


def validate_trainer(db, gym_id, user_id):
    if user_id is None:
        return
    found = db.scalar(select(GymUser.id).join(User).where(
        GymUser.gym_id == gym_id, GymUser.user_id == user_id,
        GymUser.role.in_([GymRole.TRAINER, GymRole.STAFF, GymRole.OWNER]),
        GymUser.is_active.is_(True), User.is_active.is_(True),
    ))
    if not found:
        raise HTTPException(422, "Assigned trainer must be active staff in this gym")
