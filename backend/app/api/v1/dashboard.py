from datetime import date, datetime, timedelta
from decimal import Decimal
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select

from app.api.deps import Database, StaffOrOwnerAccess
from app.core.security import utcnow
from app.core.time import business_today, as_utc, database_timestamp_utc
from app.services.memberships import effective_status
from app.models.attendance import AttendanceStatus, MemberAttendance, PunchSource
from app.models.gym import Gym
from app.models.member import Member, MemberStatus
from app.models.member_membership import MemberMembership, MembershipStatus
from app.models.payment import Payment, PaymentStatus
from app.schemas.dashboard import (
    DashboardAbsenteeItem,
    DashboardActivityItem,
    DashboardDueItem,
    DashboardExpiringItem,
    DashboardKPIs,
    DashboardLiveFloorItem,
    DashboardOverviewRead,
)

router = APIRouter(prefix="/gyms/{gym_id}/dashboard", tags=["dashboard"])


def str_val(val: object) -> str:
    return val.value if hasattr(val, "value") else str(val)


@router.get("/overview", response_model=DashboardOverviewRead)
def get_dashboard_overview(
    gym_id: int,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    today = business_today()
    now = utcnow()
    month_start = today.replace(day=1)
    seven_days_ago = today - timedelta(days=7)
    seven_days_later = today + timedelta(days=7)

    # 1. Attendance KPIs
    today_checkins = (
        db.scalar(
            select(func.count(MemberAttendance.id)).where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.attendance_date == today,
            )
        )
        or 0
    )

    currently_on_floor = (
        db.scalar(
            select(func.count(MemberAttendance.id)).where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.status == AttendanceStatus.INSIDE,
            )
        )
        or 0
    )

    crowd_level = (
        "low"
        if currently_on_floor <= 5
        else "moderate"
        if currently_on_floor <= 15
        else "high"
        if currently_on_floor <= 30
        else "peak"
    )

    # 2. Financial KPIs
    today_collection = (
        db.scalar(
            select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
                Payment.gym_id == gym_id,
                Payment.payment_date == today,
                Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
            )
        )
        or Decimal("0.00")
    )

    this_month_collection = (
        db.scalar(
            select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
                Payment.gym_id == gym_id,
                Payment.payment_date >= month_start,
                Payment.payment_date <= today,
                Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
            )
        )
        or Decimal("0.00")
    )

    # 3. Member counts
    total_members = (
        db.scalar(select(func.count(Member.id)).where(Member.gym_id == gym_id)) or 0
    )
    total_active_members = (
        db.scalar(
            select(func.count(Member.id)).where(
                Member.gym_id == gym_id, Member.status == MemberStatus.ACTIVE
            )
        )
        or 0
    )

    # 4. Expiring soon memberships (< 7 days)
    expiring_memberships = db.scalars(
        select(MemberMembership)
        .where(
            MemberMembership.gym_id == gym_id,
            effective_status() == MembershipStatus.ACTIVE.value,
            MemberMembership.end_date >= today,
            MemberMembership.end_date <= seven_days_later,
        )
        .order_by(MemberMembership.end_date.asc())
    ).all()
    expiring_soon_count = len(expiring_memberships)

    expiring_items: list[DashboardExpiringItem] = []
    for em in expiring_memberships[:5]:
        member = em.member or db.scalar(select(Member).where(Member.id == em.member_id))
        days_rem = (em.end_date - today).days
        expiring_items.append(
            DashboardExpiringItem(
                membership_id=em.id,
                member_id=em.member_id,
                member_name=member.full_name if member else "Member",
                member_code=member.member_code if member else "",
                phone=member.phone if member else "",
                plan_name=em.plan_name_snapshot,
                end_date=em.end_date,
                days_remaining=days_rem,
            )
        )

    # 5. Pending Balance Dues
    active_memberships = db.scalars(
        select(MemberMembership)
        .where(
            MemberMembership.gym_id == gym_id,
        )
        .order_by(MemberMembership.end_date.asc())
    ).all()

    due_items: list[DashboardDueItem] = []
    total_dues_amount = Decimal("0.00")
    for m in active_memberships:
        paid = (
            db.scalar(
                select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
                    Payment.gym_id == gym_id,
                    Payment.membership_id == m.id,
                    Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
                )
            )
            or Decimal("0.00")
        )
        if paid < m.agreed_price:
            bal = m.agreed_price - paid
            total_dues_amount += bal
            if len(due_items) < 5:
                member = m.member or db.scalar(select(Member).where(Member.id == m.member_id))
                due_items.append(
                    DashboardDueItem(
                        membership_id=m.id,
                        member_id=m.member_id,
                        member_name=member.full_name if member else "Member",
                        member_code=member.member_code if member else "",
                        phone=member.phone if member else "",
                        plan_name=m.plan_name_snapshot,
                        agreed_price=m.agreed_price,
                        total_paid=paid,
                        balance_due=bal,
                    )
                )

    # 6. Absentee Members (7+ Days Inactive)
    active_members = db.scalars(
        select(Member)
        .where(Member.gym_id == gym_id, Member.status == MemberStatus.ACTIVE)
        .order_by(Member.full_name.asc())
    ).all()

    absentee_items: list[DashboardAbsenteeItem] = []
    for am in active_members:
        last_visit = db.scalar(
            select(MemberAttendance.attendance_date)
            .where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.member_id == am.id,
            )
            .order_by(MemberAttendance.check_in_time.desc())
            .limit(1)
        )
        if not last_visit or last_visit < seven_days_ago:
            days_ago = (today - last_visit).days if last_visit else None
            absentee_items.append(
                DashboardAbsenteeItem(
                    member_id=am.id,
                    member_name=am.full_name,
                    member_code=am.member_code,
                    phone=am.phone,
                    last_visit_date=last_visit,
                    days_since_last_visit=days_ago,
                )
            )
    absentee_count = len(absentee_items)

    # 7. Live Floor Roster (Top 6 athletes currently inside)
    inside_records = db.scalars(
        select(MemberAttendance)
        .where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.status == AttendanceStatus.INSIDE,
        )
        .order_by(MemberAttendance.check_in_time.desc(), MemberAttendance.id.desc())
        .limit(6)
    ).all()

    live_floor_items: list[DashboardLiveFloorItem] = []
    for ir in inside_records:
        member = ir.member or db.scalar(select(Member).where(Member.id == ir.member_id))
        membership_rec = ir.membership or db.scalar(
            select(MemberMembership).where(
                MemberMembership.gym_id == gym_id,
                MemberMembership.member_id == ir.member_id,
                effective_status() == MembershipStatus.ACTIVE.value,
            )
        )
        minutes_inside = max(0, int((now - ir.check_in_time).total_seconds() // 60))
        live_floor_items.append(
            DashboardLiveFloorItem(
                attendance_id=ir.id,
                member_id=ir.member_id,
                member_name=member.full_name if member else "Member",
                member_code=member.member_code if member else "",
                member_photo_url=member.photo_url if member else None,
                check_in_time=ir.check_in_time,
                minutes_inside=minutes_inside,
                plan_name=membership_rec.plan_name_snapshot if membership_rec else None,
            )
        )

    # 8. Unified Recent Activity Stream (Top 8 events)
    activities: list[tuple[datetime, DashboardActivityItem]] = []

    # Latest 5 payments
    recent_payments = db.scalars(
        select(Payment)
        .where(Payment.gym_id == gym_id, Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]))
        .order_by(Payment.created_at.desc())
        .limit(5)
    ).all()
    for p in recent_payments:
        event_time = database_timestamp_utc(p.created_at)
        member = p.member or db.scalar(select(Member).where(Member.id == p.member_id))
        method_name = str_val(p.payment_method).upper()
        activities.append(
            (
                event_time,
                DashboardActivityItem(
                    id=f"pay-{p.id}",
                    activity_type="payment",
                    timestamp=event_time,
                    title=f"Fee Collected: ₹{p.amount_paid}",
                    description=f"Received from {member.full_name if member else 'Member'} via {method_name}",
                    member_name=member.full_name if member else None,
                    member_code=member.member_code if member else None,
                    amount=p.amount_paid,
                ),
            )
        )

    # Latest 5 attendance check-ins
    recent_punches = db.scalars(
        select(MemberAttendance)
        .where(MemberAttendance.gym_id == gym_id)
        .order_by(func.coalesce(MemberAttendance.check_out_time, MemberAttendance.check_in_time).desc(), MemberAttendance.id.desc())
        .limit(5)
    ).all()
    for a in recent_punches:
        member = a.member or db.scalar(select(Member).where(Member.id == a.member_id))
        source_label = str_val(a.punch_source).replace("_", " ").capitalize()
        is_inside = str_val(a.status) == "inside"
        event_time = as_utc(a.check_in_time if is_inside else (a.check_out_time or a.check_in_time))
        activities.append(
            (
                event_time,
                DashboardActivityItem(
                    id=f"att-{a.id}",
                    activity_type="check_in" if is_inside else "check_out",
                    timestamp=event_time,
                    title=f"{'Punched IN' if is_inside else 'Punched OUT'}: {member.full_name if member else 'Member'}",
                    description=(
                        f"{source_label} entry · {a.duration_minutes}m workout"
                        if a.duration_minutes
                        else f"{source_label} entry"
                    ),
                    member_name=member.full_name if member else None,
                    member_code=member.member_code if member else None,
                ),
            )
        )

    # Latest 5 registered members
    recent_members = db.scalars(
        select(Member)
        .where(Member.gym_id == gym_id)
        .order_by(Member.created_at.desc())
        .limit(5)
    ).all()
    for rm in recent_members:
        event_time = database_timestamp_utc(rm.created_at)
        activities.append(
            (
                event_time,
                DashboardActivityItem(
                    id=f"mem-{rm.id}",
                    activity_type="member_joined",
                    timestamp=event_time,
                    title=f"New Member Joined: {rm.full_name}",
                    description=f"Enrolled as {rm.member_code} ({rm.phone})",
                    member_name=rm.full_name,
                    member_code=rm.member_code,
                ),
            )
        )

    activities.sort(key=lambda x: x[0], reverse=True)
    recent_activity = [act for _, act in activities[:8]]

    gym = membership.gym
    return DashboardOverviewRead(
        gym_id=gym_id,
        gym_name=gym.name,
        kpis=DashboardKPIs(
            today_checkins=today_checkins,
            currently_on_floor=currently_on_floor,
            crowd_level=crowd_level,
            today_collection=today_collection,
            this_month_collection=this_month_collection,
            total_active_members=total_active_members,
            total_members=total_members,
            expiring_soon_count=expiring_soon_count,
            total_dues_amount=total_dues_amount,
            absentee_count=absentee_count,
        ),
        live_floor=live_floor_items,
        expiring_soon=expiring_items,
        pending_dues=due_items,
        absentees=absentee_items[:5],
        recent_activity=recent_activity,
    )
