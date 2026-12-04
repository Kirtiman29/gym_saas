from datetime import date, datetime, timedelta
from decimal import Decimal

from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.api.deps import Database, GymAccess, StaffOrOwnerAccess
from app.core.security import utcnow
from app.core.time import business_today
from app.services.access import member_scope
from app.services.memberships import effective_status, lock_member
from app.services.passes import create_pass, read_pass
from app.models import (
    AttendanceStatus, Gym, Member, MemberAttendance, MemberMembership,
    MembershipStatus, Payment, PunchSource, User,
)
from app.schemas.attendance import (
    AbsenteeMemberItem, AttendanceAnalyticsSummary, AttendanceList,
    AttendancePunchIn, AttendancePunchOut, AttendanceQuickToggle,
    AttendanceRead, LiveFloorRosterItem, LiveFloorSummary,
    MemberAttendanceStats, MemberDigitalPass,
)
from app.services.audit import audit

router = APIRouter(prefix="/gyms/{gym_id}/attendance", tags=["Attendance"])


def eligible_membership(db, member, gym_id):
    if str_val(member.status) != "active":
        raise HTTPException(400, f"Member is {str_val(member.status)}; only active members may check in")
    plan = db.scalar(select(MemberMembership).where(
        MemberMembership.gym_id == gym_id, MemberMembership.member_id == member.id,
        effective_status() == MembershipStatus.ACTIVE.value,
    ).order_by(MemberMembership.end_date.desc()).with_for_update())
    if not plan:
        raise HTTPException(400, "A current, unfrozen membership is required to check in")
    return plan


def str_val(val) -> str:
    return getattr(val, "value", str(val)) if val is not None else ""


def compute_membership_timing(m: MemberMembership | None) -> tuple[int | None, bool]:
    if not m:
        return None, False
    today = business_today()
    status_str = str_val(m.status)
    if status_str in ("cancelled", "frozen"):
        return 0, False
    if today > m.end_date:
        return 0, False
    if today < m.start_date:
        return (m.end_date - m.start_date).days + 1, False
    days = (m.end_date - today).days + 1
    expiring = (status_str == "active") and (0 <= (m.end_date - today).days <= 7)
    return days, expiring


def auto_checkout_stale_sessions(db: Database, gym_id: int, max_hours: int = 4) -> int:
    cutoff = utcnow() - timedelta(hours=max_hours)
    candidates = db.execute(
        select(MemberAttendance.id, MemberAttendance.member_id).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.status == AttendanceStatus.INSIDE,
            MemberAttendance.check_in_time <= cutoff,
        ).order_by(MemberAttendance.member_id, MemberAttendance.id)
    ).all()

    updated = 0
    for attendance_id, member_id in candidates:
        # Same lock order as manual check-out. Re-read after waiting: a manual
        # check-out may have committed since the initial candidate query.
        if lock_member(db, member_id, gym_id) is None:
            continue
        r = db.scalar(select(MemberAttendance).where(
            MemberAttendance.id == attendance_id,
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.status == AttendanceStatus.INSIDE,
            MemberAttendance.check_in_time <= cutoff,
        ).with_for_update().execution_options(populate_existing=True))
        if r is None:
            continue
        r.check_out_time = r.check_in_time + timedelta(hours=max_hours)
        r.duration_minutes = max_hours * 60
        r.status = AttendanceStatus.AUTO_CHECKED_OUT
        note_suffix = f" [Auto checked-out after {max_hours} hours]"
        r.notes = (r.notes or "") + note_suffix
        audit(db, "attendance.auto_checkout", gym_id=gym_id)
        updated += 1
    if updated:
        db.commit()
    return updated


def find_member_for_attendance(
    db: Database, gym_id: int, member_id: int | None, member_code: str | None, phone: str | None, qr_token: str | None = None
) -> Member:
    if qr_token:
        member_id = read_pass(qr_token, gym_id)
    query = select(Member).where(Member.gym_id == gym_id)
    if member_id:
        query = query.where(Member.id == member_id)
    elif member_code:
        query = query.where(Member.member_code.ilike(member_code.strip()))
    elif phone:
        query = query.where(Member.phone.ilike(f"%{phone.strip()}%"))
    else:
        raise HTTPException(400, "Please provide member ID, member code, or phone number.")

    matches = db.scalars(query.limit(2)).all()
    if len(matches) > 1:
        raise HTTPException(409, "Multiple members match; use the exact member code")
    member = matches[0] if matches else None
    if not member:
        raise HTTPException(404, "Member not found in this gym.")
    return member


def get_member_balance_due(db: Database, gym_id: int, member_id: int) -> Decimal:
    memberships = db.scalars(
        select(MemberMembership).where(
            MemberMembership.gym_id == gym_id,
            MemberMembership.member_id == member_id,
        )
    ).all()
    if not memberships:
        return Decimal("0.00")

    total_agreed = sum((m.agreed_price for m in memberships), Decimal("0.00"))
    membership_ids = [m.id for m in memberships]
    paid_sum = db.scalar(
        select(func.coalesce(func.sum(Payment.amount_paid), Decimal("0.00"))).where(
            Payment.gym_id == gym_id,
            Payment.membership_id.in_(membership_ids),
            Payment.payment_status.in_(["paid", "partial"]),
        )
    ) or Decimal("0.00")

    return max(Decimal("0.00"), total_agreed - paid_sum)


def enrich_attendance(db: Database, r: MemberAttendance) -> AttendanceRead:
    member = r.member or db.get(Member, r.member_id)
    membership = r.membership or (db.get(MemberMembership, r.membership_id) if r.membership_id else None)
    recorder = r.recorded_by or (db.get(User, r.recorded_by_user_id) if r.recorded_by_user_id else None)

    plan_name = membership.plan_name_snapshot if membership else None
    membership_status = str_val(membership.status) if membership else None
    days_remaining, is_expiring_soon = compute_membership_timing(membership)
    balance_due = get_member_balance_due(db, r.gym_id, r.member_id)

    return AttendanceRead(
        id=r.id,
        gym_id=r.gym_id,
        member_id=r.member_id,
        membership_id=r.membership_id,
        check_in_time=r.check_in_time,
        check_out_time=r.check_out_time,
        attendance_date=r.attendance_date,
        duration_minutes=r.duration_minutes,
        punch_source=r.punch_source,
        status=r.status,
        notes=r.notes,
        recorded_by_user_id=r.recorded_by_user_id,
        created_at=r.created_at,
        updated_at=r.updated_at,
        member_name=member.full_name if member else "Member",
        member_code=member.member_code if member else "",
        member_phone=member.phone if member else None,
        member_photo_url=member.photo_url if member else None,
        plan_name=plan_name,
        recorder_name=recorder.full_name if recorder else None,
        membership_status=membership_status,
        membership_days_remaining=days_remaining,
        membership_is_expiring_soon=is_expiring_soon,
        balance_due=balance_due,
    )


@router.post("/punch-in", response_model=AttendanceRead)
def punch_in_member(gym_id: int, body: AttendancePunchIn, actor: StaffOrOwnerAccess, db: Database):
    member = find_member_for_attendance(db, gym_id, body.member_id, body.member_code, body.phone, body.qr_token)
    member = lock_member(db, member.id, gym_id)
    active_membership = eligible_membership(db, member, gym_id)

    # Check for active session
    existing = db.scalar(
        select(MemberAttendance).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member.id,
            MemberAttendance.status == AttendanceStatus.INSIDE,
        ).with_for_update()
    )
    if existing:
        time_str = existing.check_in_time.strftime("%I:%M %p")
        raise HTTPException(
            400,
            f"Member '{member.full_name}' is already checked in since {time_str}. Please punch out first."
        )

    now = utcnow()
    attendance = MemberAttendance(
        gym_id=gym_id,
        member_id=member.id,
        membership_id=active_membership.id if active_membership else None,
        check_in_time=now,
        attendance_date=business_today(),
        punch_source=body.punch_source,
        status=AttendanceStatus.INSIDE,
        notes=body.notes.strip() if body.notes else None,
        recorded_by_user_id=actor.user.id,
    )
    db.add(attendance)
    audit(db, "attendance.punch_in", actor.user_id, gym_id)
    db.commit()
    db.refresh(attendance)

    return enrich_attendance(db, attendance)


@router.post("/{attendance_id}/punch-out", response_model=AttendanceRead)
def punch_out_member(gym_id: int, attendance_id: int, body: AttendancePunchOut, actor: StaffOrOwnerAccess, db: Database):
    target_member = db.scalar(select(MemberAttendance.member_id).where(MemberAttendance.id == attendance_id, MemberAttendance.gym_id == gym_id))
    if target_member is not None:
        lock_member(db, target_member, gym_id)
    record = db.scalar(
        select(MemberAttendance).where(
            MemberAttendance.id == attendance_id,
            MemberAttendance.gym_id == gym_id,
        ).with_for_update().execution_options(populate_existing=True)
    )
    if not record:
        raise HTTPException(404, "Attendance record not found.")

    if record.status != AttendanceStatus.INSIDE:
        raise HTTPException(400, f"Member has already been punched out with status '{str_val(record.status)}'.")

    now = utcnow()
    record.check_out_time = now
    diff_seconds = (now - record.check_in_time).total_seconds()
    record.duration_minutes = max(1, int(diff_seconds // 60))
    record.status = AttendanceStatus.COMPLETED
    if body.notes:
        record.notes = (record.notes + " · " if record.notes else "") + body.notes.strip()

    audit(db, "attendance.punch_out", actor.user_id, gym_id)
    db.commit()
    db.refresh(record)

    return enrich_attendance(db, record)


@router.post("/quick-toggle", response_model=AttendanceRead)
def quick_toggle_punch(gym_id: int, body: AttendanceQuickToggle, actor: StaffOrOwnerAccess, db: Database):
    member = find_member_for_attendance(db, gym_id, body.member_id, body.member_code, body.phone, body.qr_token)
    member = lock_member(db, member.id, gym_id)

    # Check if currently inside
    active_record = db.scalar(
        select(MemberAttendance).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member.id,
            MemberAttendance.status == AttendanceStatus.INSIDE,
        ).with_for_update()
    )

    if active_record:
        if body.qr_token:
            # A repeated scanner event must never turn a check-in into a check-out.
            return enrich_attendance(db, active_record)
        # Punch out
        now = utcnow()
        active_record.check_out_time = now
        diff_seconds = (now - active_record.check_in_time).total_seconds()
        active_record.duration_minutes = max(1, int(diff_seconds // 60))
        active_record.status = AttendanceStatus.COMPLETED
        if body.notes:
            active_record.notes = (active_record.notes + " · " if active_record.notes else "") + body.notes.strip()
        audit(db, "attendance.quick_toggle.punch_out", actor.user_id, gym_id)
        db.commit()
        db.refresh(active_record)
        return enrich_attendance(db, active_record)
    else:
        # Punch in
        active_membership = eligible_membership(db, member, gym_id)
        now = utcnow()
        record = MemberAttendance(
            gym_id=gym_id,
            member_id=member.id,
            membership_id=active_membership.id if active_membership else None,
            check_in_time=now,
            attendance_date=business_today(),
            punch_source=body.punch_source,
            status=AttendanceStatus.INSIDE,
            notes=body.notes.strip() if body.notes else None,
            recorded_by_user_id=actor.user.id,
        )
        db.add(record)
        audit(db, "attendance.quick_toggle.punch_in", actor.user_id, gym_id)
        db.commit()
        db.refresh(record)
        return enrich_attendance(db, record)


@router.get("/live", response_model=LiveFloorSummary)
def get_live_floor(gym_id: int, actor: GymAccess, db: Database):
    auto_checkout_stale_sessions(db, gym_id, max_hours=4)
    now = utcnow()

    records = db.scalars(
        select(MemberAttendance).where(
            member_scope(actor, MemberAttendance),
            MemberAttendance.status == AttendanceStatus.INSIDE,
        ).order_by(MemberAttendance.check_in_time.desc(), MemberAttendance.id.desc())
    ).all()

    items: list[LiveFloorRosterItem] = []
    for r in records:
        member = r.member or db.get(Member, r.member_id)
        membership = r.membership or (db.get(MemberMembership, r.membership_id) if r.membership_id else None)
        minutes_inside = max(0, int((now - r.check_in_time).total_seconds() // 60))
        balance = get_member_balance_due(db, gym_id, r.member_id)
        _, is_expiring = compute_membership_timing(membership)

        items.append(
            LiveFloorRosterItem(
                attendance_id=r.id,
                member_id=r.member_id,
                member_name=member.full_name if member else "Member",
                member_code=member.member_code if member else "",
                member_phone=member.phone if member else None,
                member_photo_url=member.photo_url if member else None,
                check_in_time=r.check_in_time,
                minutes_inside=minutes_inside,
                plan_name=membership.plan_name_snapshot if membership else None,
                membership_status=str_val(membership.status) if membership else None,
                membership_is_expiring_soon=is_expiring,
                balance_due=balance,
                punch_source=r.punch_source,
            )
        )

    count = len(items)
    if count <= 15:
        crowd = "low"
    elif count <= 30:
        crowd = "moderate"
    elif count <= 45:
        crowd = "high"
    else:
        crowd = "peak"

    return LiveFloorSummary(
        currently_inside_count=count,
        crowd_level=crowd,
        items=items,
    )


@router.get("", response_model=AttendanceList)
def list_attendance(
    gym_id: int,
    actor: GymAccess,
    db: Database,
    log_date: date | None = Query(default=None),
    status: str | None = Query(default=None),
    q: str | None = Query(default=None),
    member_id: int | None = Query(default=None),
    offset: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=100),
):
    query = select(MemberAttendance).where(member_scope(actor, MemberAttendance))

    if member_id:
        query = query.where(MemberAttendance.member_id == member_id)
    else:
        if log_date:
            query = query.where(MemberAttendance.attendance_date == log_date)
        if status and status != "all":
            query = query.where(MemberAttendance.status == status)

        if q and q.strip():
            term = f"%{q.strip()}%"
            query = query.join(Member, MemberAttendance.member_id == Member.id).where(
                or_(
                    Member.full_name.ilike(term),
                    Member.member_code.ilike(term),
                    Member.phone.ilike(term),
                )
            )

    total = db.scalar(select(func.count()).select_from(query.subquery())) or 0
    records = db.scalars(
        query.order_by(MemberAttendance.check_in_time.desc()).offset(offset).limit(limit)
    ).all()

    items = [enrich_attendance(db, r) for r in records]
    return AttendanceList(items=items, total=total, offset=offset, limit=limit)


@router.get("/analytics", response_model=AttendanceAnalyticsSummary)
def get_attendance_analytics(gym_id: int, actor: GymAccess, db: Database):
    today = business_today()
    first_of_month = today.replace(day=1)

    today_checkins = db.scalar(
        select(func.count(MemberAttendance.id)).where(
            member_scope(actor, MemberAttendance),
            MemberAttendance.attendance_date == today,
        )
    ) or 0

    currently_on_floor = db.scalar(
        select(func.count(MemberAttendance.id)).where(
            member_scope(actor, MemberAttendance),
            MemberAttendance.status == AttendanceStatus.INSIDE,
        )
    ) or 0

    avg_duration = db.scalar(
        select(func.coalesce(func.avg(MemberAttendance.duration_minutes), 0)).where(
            member_scope(actor, MemberAttendance),
            MemberAttendance.attendance_date >= first_of_month,
            MemberAttendance.duration_minutes.isnot(None),
            MemberAttendance.duration_minutes > 0,
        )
    ) or 0

    month_total_visits = db.scalar(
        select(func.count(MemberAttendance.id)).where(
            member_scope(actor, MemberAttendance),
            MemberAttendance.attendance_date >= first_of_month,
        )
    ) or 0

    seven_days_ago = today - timedelta(days=7)
    # Active members with no checkin in >= 7 days
    active_member_ids = db.scalars(
        select(Member.id).where(
            member_scope(actor),
            Member.status == "active",
        )
    ).all()

    recent_visitors = set(
        db.scalars(
            select(MemberAttendance.member_id).where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.attendance_date >= seven_days_ago,
            )
        ).all()
    )
    absentee_count = sum(1 for m_id in active_member_ids if m_id not in recent_visitors)

    return AttendanceAnalyticsSummary(
        today_checkins=today_checkins,
        currently_on_floor=currently_on_floor,
        avg_duration_minutes=int(round(avg_duration)),
        month_total_visits=month_total_visits,
        absentee_7_days_count=absentee_count,
        peak_hours_description="Morning: 6:00 AM – 9:00 AM · Evening: 6:00 PM – 9:00 PM",
    )


@router.get("/absentees", response_model=list[AbsenteeMemberItem])
def get_absentee_members(gym_id: int, actor: GymAccess, db: Database):
    today = business_today()
    seven_days_ago = today - timedelta(days=7)

    members = db.scalars(
        select(Member).where(
            member_scope(actor),
            Member.status == "active",
        ).order_by(Member.full_name)
    ).all()

    items: list[AbsenteeMemberItem] = []
    for m in members:
        last_visit = db.scalar(
            select(MemberAttendance.attendance_date).where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.member_id == m.id,
            ).order_by(MemberAttendance.check_in_time.desc()).limit(1)
        )

        if not last_visit or last_visit < seven_days_ago:
            days_since = (today - last_visit).days if last_visit else None
            # Get plan snapshot
            membership = db.scalar(
                select(MemberMembership).where(
                    MemberMembership.gym_id == gym_id,
                    MemberMembership.member_id == m.id,
                ).order_by(MemberMembership.end_date.desc()).limit(1)
            )

            items.append(
                AbsenteeMemberItem(
                    member_id=m.id,
                    member_name=m.full_name,
                    member_code=m.member_code,
                    phone=m.phone,
                    email=m.email,
                    photo_url=m.photo_url,
                    plan_name=membership.plan_name_snapshot if membership else None,
                    membership_status=str_val(membership.status) if membership else None,
                    days_since_last_visit=days_since,
                    last_visit_date=last_visit,
                )
            )

    # Sort by longest absent first (None last visit at the very top)
    items.sort(key=lambda x: (x.days_since_last_visit is not None, -(x.days_since_last_visit or 99999)))
    return items


@router.get("/members/{member_id}/stats", response_model=MemberAttendanceStats)
def get_member_attendance_stats(gym_id: int, member_id: int, actor: GymAccess, db: Database):
    member = db.scalar(select(Member).where(Member.id == member_id, member_scope(actor)))
    if not member:
        raise HTTPException(404, "Member not found.")

    today = business_today()
    first_of_month = today.replace(day=1)

    total_visits = db.scalar(
        select(func.count(MemberAttendance.id)).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member_id,
        )
    ) or 0

    visits_this_month = db.scalar(
        select(func.count(MemberAttendance.id)).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member_id,
            MemberAttendance.attendance_date >= first_of_month,
        )
    ) or 0

    last_record = db.scalar(
        select(MemberAttendance).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member_id,
        ).order_by(MemberAttendance.check_in_time.desc()).limit(1)
    )

    avg_duration = db.scalar(
        select(func.coalesce(func.avg(MemberAttendance.duration_minutes), 0)).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member_id,
            MemberAttendance.duration_minutes.isnot(None),
            MemberAttendance.duration_minutes > 0,
        )
    ) or 0

    # Calculate streak (consecutive days visited looking back from today/yesterday)
    streak = 0
    check_day = today
    # If not visited today, check if visited yesterday to keep active streak
    visited_today = db.scalar(
        select(MemberAttendance.id).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member_id,
            MemberAttendance.attendance_date == today,
        ).limit(1)
    )
    if not visited_today:
        check_day = today - timedelta(days=1)

    while True:
        visited = db.scalar(
            select(MemberAttendance.id).where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.member_id == member_id,
                MemberAttendance.attendance_date == check_day,
            ).limit(1)
        )
        if visited:
            streak += 1
            check_day = check_day - timedelta(days=1)
        else:
            break

    # Recent 10 logs
    recent_records = db.scalars(
        select(MemberAttendance).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.member_id == member_id,
        ).order_by(MemberAttendance.check_in_time.desc()).limit(10)
    ).all()

    recent_history = [enrich_attendance(db, r) for r in recent_records]

    return MemberAttendanceStats(
        member_id=member_id,
        total_visits_lifetime=total_visits,
        visits_this_month=visits_this_month,
        current_streak_days=streak,
        last_visit_at=last_record.check_in_time if last_record else None,
        avg_duration_minutes=int(round(avg_duration)),
        recent_history=recent_history,
    )


@router.get("/members/{member_id}/digital-pass", response_model=MemberDigitalPass)
def get_member_digital_pass(gym_id: int, member_id: int, actor: GymAccess, db: Database):
    member = db.scalar(select(Member).where(Member.id == member_id, member_scope(actor)))
    if not member:
        raise HTTPException(404, "Member not found.")

    gym = db.get(Gym, gym_id)
    active_membership = db.scalar(
        select(MemberMembership).where(
            MemberMembership.gym_id == gym_id,
            MemberMembership.member_id == member.id,
            effective_status() == MembershipStatus.ACTIVE.value,
        ).order_by(MemberMembership.end_date.desc()).limit(1)
    )

    qr_payload, qr_image = create_pass(gym_id, member.id)
    balance = get_member_balance_due(db, gym_id, member.id)

    return MemberDigitalPass(
        member_id=member.id,
        member_code=member.member_code,
        full_name=member.full_name,
        photo_url=member.photo_url,
        gym_name=gym.name if gym else "Gym Club",
        gym_logo_url=gym.logo_url if gym else None,
        plan_name=active_membership.plan_name_snapshot if active_membership else "No Active Plan",
        membership_status=str_val(active_membership.status) if active_membership else "inactive",
        valid_until=active_membership.end_date if active_membership else None,
        qr_data=qr_payload,
        qr_image=qr_image,
        balance_due=balance,
    )
