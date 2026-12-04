from datetime import date, datetime, time

from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import func, select

from app.api.deps import Database, PlatformAdmin
from app.models import AuditLog, Gym, GymRole, GymStatus, GymUser, MembershipPlan, User
from app.schemas.admin import AdminGymRead, AdminOverview, AuditList
from app.schemas.gym import GymRead, GymStatusUpdate
from app.schemas.membership_plan import PlanList
from app.services.audit import audit

router = APIRouter(prefix="/admin", tags=["Platform Admin"])


def find_gym(db: Database, gym_id: int) -> Gym:
    gym = db.get(Gym, gym_id)
    if not gym:
        raise HTTPException(404, "Gym not found")
    return gym


@router.get("/overview", response_model=AdminOverview)
def overview(admin: PlatformAdmin, db: Database):
    counts = {status.value: count for status, count in db.execute(
        select(Gym.status, func.count()).group_by(Gym.status)
    )}
    return {"total": sum(counts.values()), **{status.value: counts.get(status.value, 0) for status in GymStatus}}


@router.get("/audit-logs", response_model=AuditList)
def list_audit_logs(
    admin: PlatformAdmin, db: Database,
    gym_id: int | None = Query(None, ge=1), actor_id: int | None = Query(None, ge=1),
    event: str = Query("", max_length=64),
    date_from: date | None = None, date_to: date | None = None,
    offset: int = Query(0, ge=0), limit: int = Query(20, ge=1, le=100),
):
    if date_from and date_to and date_from > date_to:
        raise HTTPException(422, "Start date must be on or before end date")
    filters = []
    if gym_id is not None:
        filters.append(AuditLog.gym_id == gym_id)
    if actor_id is not None:
        filters.append(AuditLog.actor_id == actor_id)
    if event.strip():
        filters.append(AuditLog.event.contains(event.strip(), autoescape=True))
    if date_from:
        filters.append(AuditLog.created_at >= datetime.combine(date_from, time.min))
    if date_to:
        filters.append(AuditLog.created_at <= datetime.combine(date_to, time.max))
    total = db.scalar(select(func.count()).select_from(AuditLog).where(*filters))
    rows = db.execute(select(
        AuditLog.id, AuditLog.actor_id, User.full_name.label("actor_name"),
        AuditLog.gym_id, Gym.name.label("gym_name"), AuditLog.event, AuditLog.created_at,
    ).outerjoin(User, User.id == AuditLog.actor_id).outerjoin(Gym, Gym.id == AuditLog.gym_id)
        .where(*filters).order_by(AuditLog.created_at.desc(), AuditLog.id.desc())
        .offset(offset).limit(limit)).mappings().all()
    return {"items": rows, "total": total, "offset": offset, "limit": limit}


@router.get("/gyms", response_model=list[GymRead])
def list_gyms(admin: PlatformAdmin, db: Database, offset: int = Query(0, ge=0), limit: int = Query(50, ge=1, le=100)):
    return db.scalars(select(Gym).order_by(Gym.id).offset(offset).limit(limit)).all()


@router.get("/gyms/{gym_id}", response_model=AdminGymRead)
def gym_details(gym_id: int, admin: PlatformAdmin, db: Database):
    gym = find_gym(db, gym_id)
    owners = db.execute(select(
        User.id, User.full_name, User.email, User.is_active, User.is_email_verified,
        GymUser.is_active.label("membership_active"),
    ).join(GymUser, GymUser.user_id == User.id).where(
        GymUser.gym_id == gym_id, GymUser.role == GymRole.OWNER,
    ).order_by(User.id)).mappings().all()
    return {**GymRead.model_validate(gym).model_dump(), "owners": owners}


@router.get("/gyms/{gym_id}/plans", response_model=PlanList)
def gym_plans(
    gym_id: int, admin: PlatformAdmin, db: Database,
    q: str = Query("", max_length=100), is_active: bool | None = None,
    offset: int = Query(0, ge=0), limit: int = Query(20, ge=1, le=100),
):
    find_gym(db, gym_id)
    filters = [MembershipPlan.gym_id == gym_id]
    if q.strip():
        filters.append(MembershipPlan.name.contains(q.strip(), autoescape=True))
    if is_active is not None:
        filters.append(MembershipPlan.is_active == is_active)
    total = db.scalar(select(func.count()).select_from(MembershipPlan).where(*filters))
    plans = db.scalars(select(MembershipPlan).where(*filters).order_by(
        MembershipPlan.is_active.desc(), MembershipPlan.id.desc(),
    ).offset(offset).limit(limit)).all()
    return {"items": plans, "total": total, "offset": offset, "limit": limit}


@router.patch("/gyms/{gym_id}/status", response_model=GymRead)
def set_gym_status(gym_id: int, data: GymStatusUpdate, admin: PlatformAdmin, db: Database):
    gym = db.get(Gym, gym_id)
    if not gym:
        raise HTTPException(404, "Gym not found")
    gym.status = data.status
    audit(db, "admin.gym_status_changed", admin.id, gym.id)
    db.commit()
    return gym
