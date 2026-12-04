from fastapi import APIRouter, Query
from sqlalchemy import select

from app.api.deps import Database, GymAccess, OwnerAccess, VerifiedUser
from app.models import GymUser
from app.schemas.gym import GymMembershipRead, GymRead, GymUpdate
from app.services.audit import audit

router = APIRouter(prefix="/gyms", tags=["Gyms"])


@router.get("", response_model=list[GymMembershipRead])
def my_gyms(user: VerifiedUser, db: Database, offset: int = Query(0, ge=0), limit: int = Query(50, ge=1, le=100)):
    memberships = db.scalars(select(GymUser).where(
        GymUser.user_id == user.id, GymUser.is_active.is_(True),
    ).order_by(GymUser.id).offset(offset).limit(limit)).all()
    # Listing includes suspended status so an owner can understand access denial.
    return [{"gym": item.gym, "role": item.role} for item in memberships]


@router.get("/{gym_id}", response_model=GymRead)
def get_gym(membership: GymAccess):
    return membership.gym


@router.patch("/{gym_id}", response_model=GymRead)
def update_gym(data: GymUpdate, membership: OwnerAccess, db: Database):
    for key, value in data.model_dump(exclude_unset=True, mode="json").items():
        setattr(membership.gym, key, value)
    audit(db, "gym.updated", membership.user_id, membership.gym_id)
    db.commit()
    return membership.gym
