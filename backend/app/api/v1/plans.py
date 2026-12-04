from fastapi import APIRouter, HTTPException, Query
from pydantic import ValidationError
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError

from app.api.deps import Database, GymAccess, OwnerAccess
from app.models.membership_plan import MembershipPlan
from app.schemas.membership_plan import PlanCreate, PlanList, PlanRead, PlanUpdate
from app.services.audit import audit

router = APIRouter(prefix="/gyms/{gym_id}/plans", tags=["Membership Plans"])


def commit_plan(db: Database) -> None:
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        if getattr(exc.orig, "args", (None,))[0] == 1062:
            raise HTTPException(409, "A plan with this name already exists in this gym") from None
        raise


@router.get("", response_model=PlanList)
def list_plans(
    membership: GymAccess, db: Database,
    q: str = Query("", max_length=100), is_active: bool | None = None,
    offset: int = Query(0, ge=0), limit: int = Query(20, ge=1, le=100),
):
    filters = [MembershipPlan.gym_id == membership.gym_id]
    if q.strip():
        filters.append(MembershipPlan.name.contains(q.strip(), autoescape=True))
    if is_active is not None:
        filters.append(MembershipPlan.is_active == is_active)
    total = db.scalar(select(func.count()).select_from(MembershipPlan).where(*filters))
    plans = db.scalars(select(MembershipPlan).where(*filters).order_by(
        MembershipPlan.is_active.desc(), MembershipPlan.id.desc(),
    ).offset(offset).limit(limit)).all()
    return {"items": plans, "total": total, "offset": offset, "limit": limit}


@router.post("", response_model=PlanRead, status_code=201)
def create_plan(data: PlanCreate, membership: OwnerAccess, db: Database):
    plan = MembershipPlan(gym_id=membership.gym_id, **data.model_dump())
    db.add(plan)
    audit(db, "plan.created", membership.user_id, membership.gym_id)
    commit_plan(db)
    return plan


@router.get("/{plan_id}", response_model=PlanRead)
def get_plan(plan_id: int, membership: GymAccess, db: Database):
    plan = db.scalar(select(MembershipPlan).where(
        MembershipPlan.id == plan_id, MembershipPlan.gym_id == membership.gym_id,
    ))
    if not plan:
        raise HTTPException(404, "Membership plan not found")
    return plan


@router.patch("/{plan_id}", response_model=PlanRead)
def update_plan(plan_id: int, data: PlanUpdate, membership: OwnerAccess, db: Database):
    plan = db.scalar(select(MembershipPlan).where(
        MembershipPlan.id == plan_id, MembershipPlan.gym_id == membership.gym_id,
    ).with_for_update())
    if not plan:
        raise HTTPException(404, "Membership plan not found")
    changes = data.model_dump(exclude_unset=True)
    if not changes:
        raise HTTPException(422, "Provide at least one plan field to update")
    # Validate the merged record, including partial changes of duration unit/value.
    merged = {name: getattr(plan, name) for name in PlanCreate.model_fields}
    try:
        PlanCreate.model_validate({**merged, **changes})
    except ValidationError as exc:
        raise HTTPException(422, [{"loc": ["body", *e["loc"]], "msg": e["msg"], "type": e["type"]} for e in exc.errors()]) from None
    previous_status = plan.is_active
    for name, value in changes.items():
        setattr(plan, name, value)
    audit(db, "plan.updated", membership.user_id, membership.gym_id)
    if previous_status != plan.is_active:
        audit(db, "plan.activated" if plan.is_active else "plan.deactivated", membership.user_id, membership.gym_id)
    commit_plan(db)
    return plan
