import calendar
from datetime import date, timedelta
from decimal import Decimal

from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import Database, GymAccess, StaffOrOwnerAccess
from app.models import (
    DurationUnit, Member, MemberMembership, MembershipPlan, MembershipStatus,
)
from app.schemas.member_membership import (
    ExpiringSummary, MembershipAssign, MembershipCancel, MembershipFreeze,
    MembershipList, MembershipRead, MembershipRenew,
)
from app.services.audit import audit
from app.services.access import member_scope
from app.services.memberships import effective_status, lock_member
from app.core.time import business_today

router = APIRouter(prefix="/gyms/{gym_id}/memberships", tags=["Memberships"])


def add_calendar_months(sourcedate: date, months: int) -> date:
    month = sourcedate.month - 1 + months
    year = sourcedate.year + month // 12
    month = month % 12 + 1
    max_days = calendar.monthrange(year, month)[1]
    day = min(sourcedate.day, max_days)
    return date(year, month, day)


def calculate_end_date(start: date, plan: MembershipPlan) -> date:
    if plan.duration_unit == DurationUnit.MONTHS:
        return add_calendar_months(start, plan.duration_value) - timedelta(days=1)
    return start + timedelta(days=plan.duration_value - 1)


def sync_status(m: MemberMembership) -> None:
    today = business_today()
    if m.status in (MembershipStatus.FROZEN, MembershipStatus.CANCELLED):
        return
    if today < m.start_date:
        m.status = MembershipStatus.UPCOMING
    elif m.start_date <= today <= m.end_date:
        m.status = MembershipStatus.ACTIVE
    else:
        m.status = MembershipStatus.EXPIRED


def validate_no_overlap(
    db: Session,
    member_id: int,
    start: date,
    end: date,
    exclude_id: int | None = None,
) -> None:
    query = select(MemberMembership).where(
        MemberMembership.member_id == member_id,
        MemberMembership.status.in_([MembershipStatus.ACTIVE, MembershipStatus.UPCOMING, MembershipStatus.FROZEN]),
        MemberMembership.end_date >= start,
        MemberMembership.start_date <= end,
    )
    if exclude_id:
        query = query.where(MemberMembership.id != exclude_id)
    conflicts = db.scalars(query.with_for_update()).all()
    if conflicts:
        c = conflicts[0]
        raise HTTPException(
            409,
            f"Overlapping membership conflict: {c.plan_name_snapshot} ({c.start_date} to {c.end_date}) is already {c.status.value}.",
        )


@router.get("", response_model=MembershipList)
def list_memberships(
    membership: GymAccess,
    db: Database,
    member_id: int | None = None,
    status: MembershipStatus | None = None,
    expiring_in_days: int | None = Query(None, ge=1, le=90),
    offset: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
):
    filters = [member_scope(membership, MemberMembership)]
    if member_id:
        filters.append(MemberMembership.member_id == member_id)
    if status:
        filters.append(effective_status() == status.value)

    today = business_today()
    if expiring_in_days:
        filters.append(effective_status() == MembershipStatus.ACTIVE.value)
        filters.append(MemberMembership.end_date >= today)
        filters.append(MemberMembership.end_date <= today + timedelta(days=expiring_in_days))

    total = db.scalar(select(func.count()).select_from(MemberMembership).where(*filters)) or 0
    records = db.scalars(
        select(MemberMembership)
        .where(*filters)
        .order_by(MemberMembership.id.desc())
        .offset(offset)
        .limit(limit)
    ).all()

    for item in records:
        sync_status(item)

    return {"items": records, "total": total, "offset": offset, "limit": limit}


@router.get("/expiring/summary", response_model=ExpiringSummary)
def get_expiring_summary(membership: GymAccess, db: Database):
    today = business_today()
    c7 = db.scalar(
        select(func.count())
        .select_from(MemberMembership)
        .where(
            member_scope(membership, MemberMembership),
            effective_status() == MembershipStatus.ACTIVE.value,
            MemberMembership.end_date >= today,
            MemberMembership.end_date <= today + timedelta(days=7),
        )
    ) or 0
    c15 = db.scalar(
        select(func.count())
        .select_from(MemberMembership)
        .where(
            member_scope(membership, MemberMembership),
            effective_status() == MembershipStatus.ACTIVE.value,
            MemberMembership.end_date >= today,
            MemberMembership.end_date <= today + timedelta(days=15),
        )
    ) or 0
    c30 = db.scalar(
        select(func.count())
        .select_from(MemberMembership)
        .where(
            member_scope(membership, MemberMembership),
            effective_status() == MembershipStatus.ACTIVE.value,
            MemberMembership.end_date >= today,
            MemberMembership.end_date <= today + timedelta(days=30),
        )
    ) or 0
    return {"expiring_7_days": c7, "expiring_15_days": c15, "expiring_30_days": c30}


@router.get("/{membership_id}", response_model=MembershipRead)
def get_membership(
    membership_id: int,
    membership: GymAccess,
    db: Database,
):
    m = db.scalar(
        select(MemberMembership).where(
            MemberMembership.id == membership_id,
            member_scope(membership, MemberMembership),
        )
    )
    if not m:
        raise HTTPException(404, "Membership not found")
    sync_status(m)
    return m


@router.post("/assign", response_model=MembershipRead, status_code=201)
def assign_membership(
    data: MembershipAssign,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    member = lock_member(db, data.member_id, membership.gym_id)
    if not member:
        raise HTTPException(404, "Member not found")

    plan = db.scalar(
        select(MembershipPlan).where(
            MembershipPlan.id == data.plan_id,
            MembershipPlan.gym_id == membership.gym_id,
        )
    )
    if not plan:
        raise HTTPException(404, "Membership plan not found")
    if not plan.is_active:
        raise HTTPException(400, "Cannot assign an inactive membership plan")

    start = data.start_date or business_today()
    end = data.end_date or calculate_end_date(start, plan)
    if end < start:
        raise HTTPException(422, "End date cannot be earlier than start date")

    validate_no_overlap(db, member.id, start, end)

    price = data.agreed_price if data.agreed_price is not None else plan.price
    today = business_today()
    status = MembershipStatus.UPCOMING if start > today else MembershipStatus.ACTIVE

    record = MemberMembership(
        gym_id=membership.gym_id,
        member_id=member.id,
        plan_id=plan.id,
        plan_name_snapshot=plan.name,
        agreed_price=price,
        currency=plan.currency,
        start_date=start,
        end_date=end,
        status=status,
        notes=data.notes,
    )
    db.add(record)
    audit(db, "membership.assigned", membership.user_id, membership.gym_id)
    db.commit()
    return record


@router.post("/{membership_id}/renew", response_model=MembershipRead, status_code=201)
def renew_membership(
    membership_id: int,
    data: MembershipRenew,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    previous = db.scalar(
        select(MemberMembership).where(
            MemberMembership.id == membership_id,
            MemberMembership.gym_id == membership.gym_id,
        )
    )
    if not previous:
        raise HTTPException(404, "Previous membership record not found")
    lock_member(db, previous.member_id, membership.gym_id)

    plan_id = data.plan_id or previous.plan_id
    if not plan_id:
        raise HTTPException(400, "Plan ID is required to renew this membership")

    plan = db.scalar(
        select(MembershipPlan).where(
            MembershipPlan.id == plan_id,
            MembershipPlan.gym_id == membership.gym_id,
        )
    )
    if not plan:
        raise HTTPException(404, "Membership plan not found")

    if not plan.is_active:
        raise HTTPException(400, "Cannot renew an inactive membership plan")
    today = business_today()
    # Next start date: if previous membership is active/upcoming, starts day after its end date.
    # If previous membership has already expired, starts today.
    if data.start_date:
        start = data.start_date
    elif previous.end_date >= today:
        start = previous.end_date + timedelta(days=1)
    else:
        start = today

    end = data.end_date or calculate_end_date(start, plan)
    if end < start:
        raise HTTPException(422, "End date cannot be earlier than start date")

    validate_no_overlap(db, previous.member_id, start, end)

    price = data.agreed_price if data.agreed_price is not None else plan.price
    status = MembershipStatus.UPCOMING if start > today else MembershipStatus.ACTIVE

    renewed = MemberMembership(
        gym_id=membership.gym_id,
        member_id=previous.member_id,
        plan_id=plan.id,
        plan_name_snapshot=plan.name,
        agreed_price=price,
        currency=plan.currency,
        start_date=start,
        end_date=end,
        status=status,
        notes=data.notes,
    )
    db.add(renewed)
    audit(db, "membership.renewed", membership.user_id, membership.gym_id)
    db.commit()
    return renewed


@router.post("/{membership_id}/freeze", response_model=MembershipRead)
def freeze_membership(
    membership_id: int,
    data: MembershipFreeze,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    member_id = db.scalar(select(MemberMembership.member_id).where(MemberMembership.id == membership_id, MemberMembership.gym_id == membership.gym_id))
    if member_id is not None:
        lock_member(db, member_id, membership.gym_id)
    m = db.scalar(
        select(MemberMembership)
        .where(
            MemberMembership.id == membership_id,
            MemberMembership.gym_id == membership.gym_id,
        )
        .with_for_update()
    )
    if not m:
        raise HTTPException(404, "Membership not found")
    sync_status(m)
    if m.status != MembershipStatus.ACTIVE:
        raise HTTPException(400, f"Only active memberships can be frozen (current status: {m.status.value})")

    m.status = MembershipStatus.FROZEN
    m.frozen_at = business_today()
    m.freeze_reason = data.reason
    audit(db, "membership.frozen", membership.user_id, membership.gym_id)
    db.commit()
    return m


@router.post("/{membership_id}/unfreeze", response_model=MembershipRead)
def unfreeze_membership(
    membership_id: int,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    member_id = db.scalar(select(MemberMembership.member_id).where(MemberMembership.id == membership_id, MemberMembership.gym_id == membership.gym_id))
    if member_id is not None:
        lock_member(db, member_id, membership.gym_id)
    m = db.scalar(
        select(MemberMembership)
        .where(
            MemberMembership.id == membership_id,
            MemberMembership.gym_id == membership.gym_id,
        )
        .with_for_update()
    )
    if not m:
        raise HTTPException(404, "Membership not found")
    if m.status != MembershipStatus.FROZEN:
        raise HTTPException(400, "Membership is not frozen")

    today = business_today()
    frozen_since = m.frozen_at or today
    days_frozen = max(0, (today - frozen_since).days)

    # Auto-extend the end date by the days frozen
    new_end = m.end_date + timedelta(days=days_frozen)
    validate_no_overlap(db, m.member_id, m.start_date, new_end, exclude_id=m.id)
    m.end_date = new_end
    m.frozen_at = None
    m.freeze_reason = None
    m.status = MembershipStatus.ACTIVE

    sync_status(m)
    audit(db, "membership.unfrozen", membership.user_id, membership.gym_id)
    db.commit()
    return m


@router.post("/{membership_id}/cancel", response_model=MembershipRead)
def cancel_membership(
    membership_id: int,
    data: MembershipCancel,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    member_id = db.scalar(select(MemberMembership.member_id).where(MemberMembership.id == membership_id, MemberMembership.gym_id == membership.gym_id))
    if member_id is not None:
        lock_member(db, member_id, membership.gym_id)
    m = db.scalar(
        select(MemberMembership)
        .where(
            MemberMembership.id == membership_id,
            MemberMembership.gym_id == membership.gym_id,
        )
        .with_for_update()
    )
    if not m:
        raise HTTPException(404, "Membership not found")
    if m.status == MembershipStatus.CANCELLED:
        raise HTTPException(400, "Membership is already cancelled")

    m.status = MembershipStatus.CANCELLED
    m.cancellation_reason = data.reason
    audit(db, "membership.cancelled", membership.user_id, membership.gym_id)
    db.commit()
    return m
