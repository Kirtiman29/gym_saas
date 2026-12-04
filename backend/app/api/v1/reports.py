import csv
import io
from collections import defaultdict
from datetime import date, datetime, timedelta
from decimal import Decimal

from fastapi import APIRouter, HTTPException, Query, Response
from sqlalchemy import func, select

from app.api.deps import Database, StaffOrOwnerAccess
from app.core.time import business_today
from app.models import (
    AttendanceStatus,
    Gym,
    Member,
    MemberAttendance,
    MemberMembership,
    MembershipStatus,
    Payment,
    PaymentMethod,
    PaymentStatus,
    User,
)
from app.schemas.report import (
    AttendanceReportRead,
    DailyAttendanceItem,
    DailyCollectionItem,
    DueReportItem,
    DuesReportRead,
    ExpiringMemberItem,
    FinancialReportRead,
    HourlyDistributionItem,
    MembershipsReportRead,
    PaymentMethodBreakdownItem,
    PlanDistributionItem,
    ReportTransactionItem,
)

router = APIRouter(prefix="/gyms/{gym_id}/reports", tags=["Reports & Analytics"])


def resolve_date_range(start_date: date | None, end_date: date | None) -> tuple[date, date]:
    today = business_today()
    resolved_end = end_date or today
    resolved_start = start_date or today.replace(day=1)
    if resolved_start > resolved_end:
        raise HTTPException(400, "start_date cannot be after end_date")
    return resolved_start, resolved_end


@router.get("/financial", response_model=FinancialReportRead)
def get_financial_report(
    membership: StaffOrOwnerAccess,
    db: Database,
    start_date: date | None = None,
    end_date: date | None = None,
):
    gym_id = membership.gym_id
    start, end = resolve_date_range(start_date, end_date)

    # Base query for payments in date range
    payments_query = (
        select(Payment, Member)
        .join(Member, Payment.member_id == Member.id)
        .where(
            Payment.gym_id == gym_id,
            Payment.payment_date >= start,
            Payment.payment_date <= end,
            Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
        )
        .order_by(Payment.payment_date.desc(), Payment.id.desc())
    )
    payments_results = db.execute(payments_query).all()

    total_collected = Decimal("0.00")
    total_transactions = len(payments_results)
    method_totals: dict[str, Decimal] = defaultdict(lambda: Decimal("0.00"))
    method_counts: dict[str, int] = defaultdict(int)
    daily_totals: dict[date, Decimal] = defaultdict(lambda: Decimal("0.00"))
    daily_counts: dict[date, int] = defaultdict(int)

    recent_txs: list[ReportTransactionItem] = []

    for payment, member in payments_results:
        amt = payment.amount_paid or Decimal("0.00")
        total_collected += amt

        # Method breakdown
        m_val = payment.payment_method.value if hasattr(payment.payment_method, "value") else str(payment.payment_method)
        method_totals[m_val] += amt
        method_counts[m_val] += 1

        # Daily breakdown
        daily_totals[payment.payment_date] += amt
        daily_counts[payment.payment_date] += 1

        if len(recent_txs) < 100:
            recent_txs.append(
                ReportTransactionItem(
                    id=payment.id,
                    receipt_number=payment.receipt_number,
                    payment_date=payment.payment_date,
                    member_name=member.full_name,
                    member_code=member.member_code,
                    amount_paid=amt,
                    total_amount=payment.total_amount,
                    balance_due=payment.balance_due,
                    payment_method=m_val,
                    payment_status=payment.payment_status.value if hasattr(payment.payment_status, "value") else str(payment.payment_status),
                    notes=payment.notes,
                )
            )

    avg_tx = (total_collected / total_transactions) if total_transactions > 0 else Decimal("0.00")

    # Build by_payment_method list
    method_labels = {
        "cash": "Cash",
        "upi": "UPI / QR",
        "card": "Debit/Credit Card",
        "bank_transfer": "Bank Transfer / NEFT",
        "cheque": "Cheque",
        "other": "Other",
    }
    all_methods = ["cash", "upi", "card", "bank_transfer", "cheque", "other"]
    by_payment_method: list[PaymentMethodBreakdownItem] = []
    for m in all_methods:
        amt = method_totals[m]
        cnt = method_counts[m]
        pct = round(float((amt / total_collected) * 100), 1) if total_collected > 0 else 0.0
        by_payment_method.append(
            PaymentMethodBreakdownItem(
                method=m,
                label=method_labels.get(m, m.title()),
                amount=amt,
                count=cnt,
                percentage=pct,
            )
        )

    # Sort daily collections chronologically
    daily_collections = [
        DailyCollectionItem(
            date=d,
            amount=daily_totals[d],
            count=daily_counts[d],
        )
        for d in sorted(daily_totals.keys())
    ]

    # Calculate overall outstanding dues in this gym
    active_mems = db.scalars(
        select(MemberMembership).where(
            MemberMembership.gym_id == gym_id,
        )
    ).all()

    total_outstanding_dues = Decimal("0.00")
    defaulters = set()
    for m in active_mems:
        paid = db.scalar(
            select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
                Payment.gym_id == gym_id,
                Payment.membership_id == m.id,
                Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
            )
        ) or Decimal("0.00")
        if paid < m.agreed_price:
            total_outstanding_dues += (m.agreed_price - paid)
            defaulters.add(m.member_id)

    return FinancialReportRead(
        start_date=start,
        end_date=end,
        total_collected=total_collected,
        total_transactions=total_transactions,
        total_outstanding_dues=total_outstanding_dues,
        defaulters_count=len(defaulters),
        average_transaction_value=round(avg_tx, 2),
        by_payment_method=by_payment_method,
        daily_collections=daily_collections,
        recent_transactions=recent_txs,
    )


@router.get("/memberships", response_model=MembershipsReportRead)
def get_memberships_report(
    membership: StaffOrOwnerAccess,
    db: Database,
    start_date: date | None = None,
    end_date: date | None = None,
):
    gym_id = membership.gym_id
    start, end = resolve_date_range(start_date, end_date)
    today = business_today()

    # Member counts
    all_members = db.scalars(
        select(Member).where(Member.gym_id == gym_id)
    ).all()
    total_members = len(all_members)
    active_members = sum(1 for m in all_members if m.status.value == "active")
    inactive_members = total_members - active_members

    new_registrations = sum(
        1 for m in all_members if m.joining_date and start <= m.joining_date <= end
    )

    # Expirations and active plans
    active_mems = db.scalars(
        select(MemberMembership).where(
            MemberMembership.gym_id == gym_id,
            MemberMembership.status == MembershipStatus.ACTIVE,
        )
    ).all()

    expiring_in_7 = 0
    expiring_in_30 = 0
    expiring_list: list[ExpiringMemberItem] = []
    member_map = {m.id: m for m in all_members}

    for am in active_mems:
        days_left = (am.end_date - today).days
        if 0 <= days_left <= 7:
            expiring_in_7 += 1
        if 0 <= days_left <= 30:
            expiring_in_30 += 1
            member = member_map.get(am.member_id)
            if member:
                expiring_list.append(
                    ExpiringMemberItem(
                        member_id=member.id,
                        member_name=member.full_name,
                        member_code=member.member_code,
                        phone=member.phone,
                        plan_name=am.plan_name_snapshot,
                        end_date=am.end_date,
                        days_remaining=days_left,
                        status="expiring_soon" if days_left <= 7 else "active",
                    )
                )

    expiring_list.sort(key=lambda x: x.days_remaining)

    # Expired count
    expired_count = db.scalar(
        select(func.count(MemberMembership.id)).where(
            MemberMembership.gym_id == gym_id,
            MemberMembership.status == MembershipStatus.EXPIRED,
        )
    ) or 0

    # Plan distribution
    all_assigned_plans = db.scalars(
        select(MemberMembership).where(MemberMembership.gym_id == gym_id)
    ).all()

    plan_stats: dict[str, dict] = defaultdict(lambda: {"active": 0, "total": 0, "revenue": Decimal("0.00")})
    for p in all_assigned_plans:
        s = plan_stats[p.plan_name_snapshot]
        s["total"] += 1
        s["revenue"] += p.agreed_price
        if p.status == MembershipStatus.ACTIVE:
            s["active"] += 1

    plan_distribution = [
        PlanDistributionItem(
            plan_name=name,
            active_count=data["active"],
            total_assigned=data["total"],
            revenue_generated=data["revenue"],
        )
        for name, data in sorted(plan_stats.items(), key=lambda x: x[1]["total"], reverse=True)
    ]

    return MembershipsReportRead(
        start_date=start,
        end_date=end,
        total_members=total_members,
        new_registrations=new_registrations,
        active_members=active_members,
        inactive_members=inactive_members,
        expiring_in_7_days=expiring_in_7,
        expiring_in_30_days=expiring_in_30,
        expired_count=expired_count,
        plan_distribution=plan_distribution,
        expiring_members=expiring_list[:50],
    )


@router.get("/attendance", response_model=AttendanceReportRead)
def get_attendance_report(
    membership: StaffOrOwnerAccess,
    db: Database,
    start_date: date | None = None,
    end_date: date | None = None,
):
    gym_id = membership.gym_id
    start, end = resolve_date_range(start_date, end_date)

    attendance_records = db.scalars(
        select(MemberAttendance).where(
            MemberAttendance.gym_id == gym_id,
            MemberAttendance.attendance_date >= start,
            MemberAttendance.attendance_date <= end,
        ).order_by(MemberAttendance.attendance_date.asc(), MemberAttendance.check_in_time.asc())
    ).all()

    total_checkins = len(attendance_records)
    unique_member_ids = set()
    daily_records: dict[date, set[int]] = defaultdict(set)
    daily_counts: dict[date, int] = defaultdict(int)
    hourly_counts: dict[int, int] = defaultdict(int)
    total_duration = 0
    duration_count = 0

    for rec in attendance_records:
        unique_member_ids.add(rec.member_id)
        daily_records[rec.attendance_date].add(rec.member_id)
        daily_counts[rec.attendance_date] += 1

        if rec.check_in_time:
            hr = rec.check_in_time.hour
            hourly_counts[hr] += 1

        if rec.duration_minutes and rec.duration_minutes > 0:
            total_duration += rec.duration_minutes
            duration_count += 1

    days_in_range = (end - start).days + 1
    avg_daily_footfall = round(total_checkins / days_in_range, 1) if days_in_range > 0 else 0.0
    avg_duration = round(total_duration / duration_count, 1) if duration_count > 0 else 0.0

    # Hourly distribution for peak hours
    hourly_distribution: list[HourlyDistributionItem] = []
    # Standard gym hours 05:00 to 23:00
    busiest_hr_int = None
    max_hr_count = -1

    for hr in range(5, 24):
        cnt = hourly_counts[hr]
        if cnt > max_hr_count and cnt > 0:
            max_hr_count = cnt
            busiest_hr_int = hr

        pct = round((cnt / total_checkins) * 100, 1) if total_checkins > 0 else 0.0
        period = "AM" if hr < 12 else "PM"
        display_hr = hr if hr <= 12 else hr - 12
        if display_hr == 0:
            display_hr = 12
        label = f"{display_hr:02d}:00 {period}"
        hourly_distribution.append(
            HourlyDistributionItem(
                hour=hr,
                label=label,
                checkin_count=cnt,
                percentage=pct,
            )
        )

    busiest_hour_str = "N/A"
    if busiest_hr_int is not None:
        period = "AM" if busiest_hr_int < 12 else "PM"
        dhr = busiest_hr_int if busiest_hr_int <= 12 else busiest_hr_int - 12
        if dhr == 0:
            dhr = 12
        busiest_hour_str = f"{dhr:02d}:00 {period} ({max_hr_count} check-ins)"

    # Busiest day
    busiest_day_str = None
    if daily_counts:
        top_day = max(daily_counts.items(), key=lambda x: x[1])
        busiest_day_str = f"{top_day[0].strftime('%b %d, %Y')} ({top_day[1]} check-ins)"

    daily_attendance = [
        DailyAttendanceItem(
            date=d,
            checkins=daily_counts[d],
            unique_members=len(daily_records[d]),
        )
        for d in sorted(daily_counts.keys())
    ]

    return AttendanceReportRead(
        start_date=start,
        end_date=end,
        total_checkins=total_checkins,
        unique_members_attended=len(unique_member_ids),
        average_daily_footfall=avg_daily_footfall,
        average_duration_minutes=avg_duration,
        busiest_hour=busiest_hour_str,
        busiest_day=busiest_day_str,
        hourly_distribution=hourly_distribution,
        daily_attendance=daily_attendance,
    )


@router.get("/dues", response_model=DuesReportRead)
def get_dues_report(
    membership: StaffOrOwnerAccess,
    db: Database,
):
    gym_id = membership.gym_id

    active_memberships = db.scalars(
        select(MemberMembership)
        .where(
            MemberMembership.gym_id == gym_id,
        )
        .order_by(MemberMembership.end_date.asc())
    ).all()

    items: list[DueReportItem] = []
    total_dues = Decimal("0.00")
    seen_members = set()

    for m in active_memberships:
        paid = db.scalar(
            select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
                Payment.gym_id == gym_id,
                Payment.membership_id == m.id,
                Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
            )
        ) or Decimal("0.00")

        if paid < m.agreed_price:
            bal = m.agreed_price - paid
            total_dues += bal
            seen_members.add(m.member_id)

            latest_date = db.scalar(
                select(Payment.payment_date)
                .where(Payment.membership_id == m.id)
                .order_by(Payment.id.desc())
                .limit(1)
            )

            member = m.member or db.scalar(select(Member).where(Member.id == m.member_id))
            items.append(
                DueReportItem(
                    member_id=m.member_id,
                    member_name=member.full_name if member else "Unknown Member",
                    member_code=member.member_code if member else "",
                    phone=member.phone if member else "",
                    membership_id=m.id,
                    plan_name=m.plan_name_snapshot,
                    total_amount=m.agreed_price,
                    amount_paid=paid,
                    balance_due=bal,
                    last_payment_date=latest_date,
                )
            )

    items.sort(key=lambda x: x.balance_due, reverse=True)

    return DuesReportRead(
        total_dues_amount=total_dues,
        defaulters_count=len(seen_members),
        items=items,
    )


@router.get("/export/csv")
def export_report_csv(
    membership: StaffOrOwnerAccess,
    db: Database,
    report_type: str = Query("financial", pattern="^(financial|dues|attendance|memberships)$"),
    start_date: date | None = None,
    end_date: date | None = None,
):
    gym_id = membership.gym_id
    start, end = resolve_date_range(start_date, end_date)

    output = io.StringIO()
    # Write UTF-8 BOM for Microsoft Excel Windows compatibility
    output.write("\ufeff")
    writer = csv.writer(output)

    if report_type == "financial":
        writer.writerow([
            "Payment ID",
            "Receipt Number",
            "Payment Date",
            "Member Name",
            "Member Code",
            "Phone",
            "Plan Snapshot",
            "Amount Paid (INR)",
            "Total Amount (INR)",
            "Balance Due (INR)",
            "Payment Method",
            "Status",
            "Notes",
        ])
        payments = db.execute(
            select(Payment, Member, MemberMembership)
            .join(Member, Payment.member_id == Member.id)
            .outerjoin(MemberMembership, Payment.membership_id == MemberMembership.id)
            .where(
                Payment.gym_id == gym_id,
                Payment.payment_date >= start,
                Payment.payment_date <= end,
            )
            .order_by(Payment.payment_date.desc(), Payment.id.desc())
        ).all()

        for p, m, mem in payments:
            method_str = p.payment_method.value if hasattr(p.payment_method, "value") else str(p.payment_method)
            status_str = p.payment_status.value if hasattr(p.payment_status, "value") else str(p.payment_status)
            plan_name = mem.plan_name_snapshot if mem else "N/A"
            writer.writerow([
                p.id,
                p.receipt_number,
                p.payment_date.isoformat(),
                m.full_name,
                m.member_code,
                m.phone,
                plan_name,
                f"{p.amount_paid:.2f}",
                f"{p.total_amount:.2f}",
                f"{p.balance_due:.2f}",
                method_str.upper(),
                status_str.upper(),
                p.notes or "",
            ])

    elif report_type == "dues":
        writer.writerow([
            "Member ID",
            "Member Name",
            "Member Code",
            "Phone",
            "Membership Plan",
            "Agreed Total (INR)",
            "Amount Paid (INR)",
            "Outstanding Due (INR)",
            "Last Payment Date",
            "Membership Validity",
            "Status",
        ])
        dues_data = get_dues_report(membership=membership, db=db)
        for d in dues_data.items:
            writer.writerow([
                d.member_id,
                d.member_name,
                d.member_code,
                d.phone,
                d.plan_name,
                f"{d.total_amount:.2f}",
                f"{d.amount_paid:.2f}",
                f"{d.balance_due:.2f}",
                d.last_payment_date.isoformat() if d.last_payment_date else "Never",
                "Active",
                "Pending Due",
            ])

    elif report_type == "attendance":
        writer.writerow([
            "Attendance ID",
            "Date",
            "Member Name",
            "Member Code",
            "Phone",
            "Check In Time",
            "Check Out Time",
            "Duration (Minutes)",
            "Status",
            "Source",
        ])
        records = db.execute(
            select(MemberAttendance, Member)
            .join(Member, MemberAttendance.member_id == Member.id)
            .where(
                MemberAttendance.gym_id == gym_id,
                MemberAttendance.attendance_date >= start,
                MemberAttendance.attendance_date <= end,
            )
            .order_by(MemberAttendance.attendance_date.desc(), MemberAttendance.check_in_time.desc())
        ).all()

        for a, m in records:
            stat = a.status.value if hasattr(a.status, "value") else str(a.status)
            src = a.punch_source.value if hasattr(a.punch_source, "value") else str(a.punch_source)
            writer.writerow([
                a.id,
                a.attendance_date.isoformat(),
                m.full_name,
                m.member_code,
                m.phone,
                a.check_in_time.strftime("%I:%M %p") if a.check_in_time else "",
                a.check_out_time.strftime("%I:%M %p") if a.check_out_time else "",
                a.duration_minutes or 0,
                stat.upper(),
                src.upper(),
            ])

    elif report_type == "memberships":
        writer.writerow([
            "Member ID",
            "Full Name",
            "Member Code",
            "Phone",
            "Email",
            "Member Status",
            "Joining Date",
            "Current Plan",
            "Plan Start Date",
            "Plan End Date",
            "Membership Status",
        ])
        members = db.scalars(
            select(Member).where(Member.gym_id == gym_id).order_by(Member.full_name.asc())
        ).all()

        for m in members:
            latest_m = db.scalar(
                select(MemberMembership)
                .where(MemberMembership.gym_id == gym_id, MemberMembership.member_id == m.id)
                .order_by(MemberMembership.end_date.desc())
                .limit(1)
            )
            m_stat = latest_m.status.value if latest_m and hasattr(latest_m.status, "value") else (str(latest_m.status) if latest_m else "N/A")
            writer.writerow([
                m.id,
                m.full_name,
                m.member_code,
                m.phone,
                m.email or "",
                m.status.value if hasattr(m.status, "value") else str(m.status),
                m.joining_date.isoformat() if m.joining_date else "",
                latest_m.plan_name_snapshot if latest_m else "None",
                latest_m.start_date.isoformat() if latest_m else "",
                latest_m.end_date.isoformat() if latest_m else "",
                m_stat.upper(),
            ])

    csv_content = output.getvalue()
    filename = f"aurum_{report_type}_report_{start}_{end}.csv"
    return Response(
        content=csv_content.encode("utf-8"),
        media_type="text/csv",
        headers={
            "Content-Disposition": f'attachment; filename="{filename}"',
            "Cache-Control": "no-cache",
        },
    )
