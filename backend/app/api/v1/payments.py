from datetime import date, datetime
from decimal import Decimal
import hashlib

from fastapi import APIRouter, Header, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import Database, GymAccess, StaffOrOwnerAccess
from app.models import (
    Gym, Member, MemberMembership, MembershipStatus, Payment, PaymentMethod,
    PaymentStatus, User,
)
from app.schemas.payment import (
    DueItem, DueList, FinancialSummary, PaymentCollectDue, PaymentCreate,
    PaymentList, PaymentRead, ReceiptDetail, ReceiptGymSnapshot,
    ReceiptMemberSnapshot,
)
from app.services.audit import audit
from app.services.access import member_scope
from app.core.time import business_today
from app.services.memberships import current_status

router = APIRouter(prefix="/gyms/{gym_id}/payments", tags=["Payments"])


def start_collection(db, gym_id, key, data, operation):
    # One lock per gym serializes receipt numbering and concurrent collections.
    db.scalar(select(Gym.id).where(Gym.id == gym_id).with_for_update())
    digest = hashlib.sha256((operation + data.model_dump_json()).encode()).hexdigest()
    previous = db.scalar(select(Payment).where(
        Payment.gym_id == gym_id, Payment.idempotency_key == key,
    ).with_for_update().execution_options(populate_existing=True))
    if previous and previous.request_hash != digest:
        raise HTTPException(409, "This payment request key was already used with different data")
    return previous, digest


def commit_payment(db: Database) -> None:
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        orig_msg = str(getattr(exc, "orig", ""))
        orig_args = getattr(exc.orig, "args", (None,))
        if (len(orig_args) > 0 and orig_args[0] == 1062) or "UNIQUE" in orig_msg.upper():
            raise HTTPException(409, "A payment with this receipt number already exists in this gym") from None
        raise


def generate_next_receipt_number(db: Database, gym_id: int) -> str:
    receipts = db.scalars(
        select(Payment.receipt_number).where(
            Payment.gym_id == gym_id,
            Payment.receipt_number.like("REC-%"),
        ).with_for_update()
    ).all()
    max_num = 0
    for r in receipts:
        suffix = r[4:]
        if suffix.isdigit():
            val = int(suffix)
            if val > max_num:
                max_num = val

    next_num = max_num + 1
    next_receipt = f"REC-{next_num:04d}"
    while db.scalar(
        select(Payment.id).where(
            Payment.gym_id == gym_id,
            Payment.receipt_number == next_receipt,
        )
    ):
        next_num += 1
        next_receipt = f"REC-{next_num:04d}"
    return next_receipt


def build_payment_read(p: Payment) -> PaymentRead:
    m_name = p.member.full_name if p.member else None
    m_code = p.member.member_code if p.member else None
    p_name = p.membership.plan_name_snapshot if p.membership else None
    c_name = p.collector.full_name if p.collector else None

    return PaymentRead(
        id=p.id,
        gym_id=p.gym_id,
        member_id=p.member_id,
        membership_id=p.membership_id,
        receipt_number=p.receipt_number,
        amount_paid=p.amount_paid,
        total_amount=p.total_amount,
        balance_due=p.balance_due,
        payment_method=p.payment_method,
        payment_status=p.payment_status,
        transaction_reference=p.transaction_reference,
        notes=p.notes,
        collected_by_user_id=p.collected_by_user_id,
        payment_date=p.payment_date,
        created_at=p.created_at,
        updated_at=p.updated_at,
        member_name=m_name,
        member_code=m_code,
        plan_name=p_name,
        collector_name=c_name,
    )


@router.get("", response_model=PaymentList)
def list_payments(
    membership: GymAccess,
    db: Database,
    member_id: int | None = None,
    membership_id: int | None = None,
    payment_method: PaymentMethod | None = None,
    payment_status: PaymentStatus | None = None,
    from_date: date | None = None,
    to_date: date | None = None,
    q: str = Query("", max_length=100),
    offset: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
):
    filters = [member_scope(membership, Payment)]
    if member_id:
        filters.append(Payment.member_id == member_id)
    if membership_id:
        filters.append(Payment.membership_id == membership_id)
    if payment_method:
        filters.append(Payment.payment_method == payment_method)
    if payment_status:
        filters.append(Payment.payment_status == payment_status)
    if from_date:
        filters.append(Payment.payment_date >= from_date)
    if to_date:
        filters.append(Payment.payment_date <= to_date)

    search = q.strip()
    if search:
        search_filter = or_(
            Payment.receipt_number.contains(search, autoescape=True),
            Payment.transaction_reference.contains(search, autoescape=True),
            Payment.member_id.in_(
                select(Member.id).where(
                    Member.gym_id == membership.gym_id,
                    or_(
                        Member.full_name.contains(search, autoescape=True),
                        Member.member_code.contains(search, autoescape=True),
                        Member.phone.contains(search, autoescape=True),
                    ),
                )
            ),
        )
        filters.append(search_filter)

    total = db.scalar(select(func.count()).select_from(Payment).where(*filters)) or 0
    records = db.scalars(
        select(Payment)
        .where(*filters)
        .order_by(Payment.id.desc())
        .offset(offset)
        .limit(limit)
    ).all()

    items = [build_payment_read(p) for p in records]
    return {"items": items, "total": total, "offset": offset, "limit": limit}


@router.get("/analytics/summary", response_model=FinancialSummary)
def get_financial_summary(membership: GymAccess, db: Database):
    today = business_today()
    gym_id = membership.gym_id

    # Today's collection
    today_sum = db.scalar(
        select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
            member_scope(membership, Payment),
            Payment.payment_date == today,
            Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
        )
    ) or Decimal("0.00")

    # This month collection
    month_start = today.replace(day=1)
    month_sum = db.scalar(
        select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
            member_scope(membership, Payment),
            Payment.payment_date >= month_start,
            Payment.payment_date <= today,
            Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
        )
    ) or Decimal("0.00")

    # All-time collected
    total_sum = db.scalar(
        select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
            member_scope(membership, Payment),
            Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
        )
    ) or Decimal("0.00")

    # Outstanding dues from memberships
    active_memberships = db.scalars(
        select(MemberMembership).where(
            member_scope(membership, MemberMembership),
        )
    ).all()

    total_dues = Decimal("0.00")
    for m in active_memberships:
        paid = db.scalar(
            select(func.coalesce(func.sum(Payment.amount_paid), 0)).where(
                Payment.gym_id == gym_id,
                Payment.membership_id == m.id,
                Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
            )
        ) or Decimal("0.00")
        if paid < m.agreed_price:
            total_dues += (m.agreed_price - paid)

    # Breakdown by method
    method_rows = db.execute(
        select(
            Payment.payment_method,
            func.coalesce(func.sum(Payment.amount_paid), 0),
        )
        .where(
            member_scope(membership, Payment),
            Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
        )
        .group_by(Payment.payment_method)
    ).all()

    by_method = {row[0].value: Decimal(str(row[1])) for row in method_rows}

    return FinancialSummary(
        today_collection=Decimal(str(today_sum)),
        this_month_collection=Decimal(str(month_sum)),
        total_collected=Decimal(str(total_sum)),
        total_outstanding_dues=total_dues,
        by_method=by_method,
    )


@router.get("/dues/list", response_model=DueList)
def get_dues_list(membership: GymAccess, db: Database):
    gym_id = membership.gym_id

    active_memberships = db.scalars(
        select(MemberMembership)
        .where(
            member_scope(membership, MemberMembership),
        )
        .order_by(MemberMembership.end_date.asc())
    ).all()

    items: list[DueItem] = []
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
                .where(Payment.membership_id == m.id, Payment.gym_id == gym_id,
                       Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]))
                .order_by(Payment.payment_date.desc(), Payment.id.desc())
                .limit(1)
            )

            member = m.member or db.scalar(select(Member).where(Member.id == m.member_id))
            items.append(
                DueItem(
                    member_id=m.member_id,
                    member_name=member.full_name if member else "Unknown Member",
                    member_code=member.member_code if member else "",
                    phone=member.phone if member else "",
                    membership_id=m.id,
                    plan_name=m.plan_name_snapshot,
                    agreed_price=m.agreed_price,
                    total_paid=paid,
                    balance_due=bal,
                    latest_payment_date=latest_date,
                    validity_period=f"{m.start_date} to {m.end_date}",
                    status=current_status(m).value,
                )
            )

    return DueList(
        items=items,
        total_dues_amount=total_dues,
        total_members_count=len(seen_members),
    )


@router.post("", response_model=PaymentRead, status_code=201)
def record_payment(
    data: PaymentCreate,
    membership: StaffOrOwnerAccess,
    db: Database,
    idempotency_key: str = Header(..., min_length=8, max_length=64),
):
    replay, request_hash = start_collection(db, membership.gym_id, idempotency_key, data, "record")
    if replay:
        return build_payment_read(replay)
    member = db.scalar(
        select(Member).where(Member.id == data.member_id, Member.gym_id == membership.gym_id)
    )
    if not member:
        raise HTTPException(404, "Member not found")

    m_membership = None
    if data.membership_id:
        m_membership = db.scalar(
            select(MemberMembership).where(
                MemberMembership.id == data.membership_id,
                MemberMembership.gym_id == membership.gym_id,
                MemberMembership.member_id == member.id,
            )
        )
        if not m_membership:
            raise HTTPException(404, "Membership not found for this member")

    # Determine total amount and balance due
    if m_membership:
        total = m_membership.agreed_price
        if data.total_amount is not None and data.total_amount != total:
            raise HTTPException(422, "Payment total must match the agreed membership price")
        prev_paid = sum(db.scalars(
            select(Payment.amount_paid).where(
                Payment.gym_id == membership.gym_id,
                Payment.membership_id == m_membership.id,
                Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
            ).with_for_update()
        ).all(), Decimal("0.00"))
        if data.amount_paid > max(Decimal("0.00"), total - prev_paid):
            raise HTTPException(422, "Payment exceeds the outstanding membership balance")
        total_paid_now = prev_paid + data.amount_paid
        bal_due = max(Decimal("0.00"), total - total_paid_now)
    else:
        total = data.total_amount if data.total_amount is not None else data.amount_paid
        if total != data.amount_paid:
            raise HTTPException(422, "Partial payments must be linked to a membership")
        bal_due = max(Decimal("0.00"), total - data.amount_paid)

    if data.amount_paid == 0 and total != 0:
        raise HTTPException(422, "Payment amount must be greater than zero")

    status = PaymentStatus.PAID if bal_due == Decimal("0.00") else PaymentStatus.PARTIAL

    receipt_no = data.receipt_number or generate_next_receipt_number(db, membership.gym_id)
    pay_date = data.payment_date or business_today()
    if pay_date > business_today():
        raise HTTPException(422, "Payment date cannot be in the future")

    record = Payment(
        gym_id=membership.gym_id,
        idempotency_key=idempotency_key,
        request_hash=request_hash,
        member_id=member.id,
        membership_id=m_membership.id if m_membership else None,
        receipt_number=receipt_no,
        amount_paid=data.amount_paid,
        total_amount=total,
        balance_due=bal_due,
        payment_method=data.payment_method,
        payment_status=status,
        transaction_reference=data.transaction_reference,
        notes=data.notes,
        collected_by_user_id=membership.user_id,
        payment_date=pay_date,
    )
    db.add(record)
    audit(db, "payment.recorded", membership.user_id, membership.gym_id)
    commit_payment(db)
    return build_payment_read(record)


@router.post("/collect-due", response_model=PaymentRead, status_code=201)
def collect_due(
    data: PaymentCollectDue,
    membership: StaffOrOwnerAccess,
    db: Database,
    idempotency_key: str = Header(..., min_length=8, max_length=64),
):
    replay, request_hash = start_collection(db, membership.gym_id, idempotency_key, data, "collect-due")
    if replay:
        return build_payment_read(replay)
    m_membership = db.scalar(
        select(MemberMembership).where(
            MemberMembership.id == data.membership_id,
            MemberMembership.gym_id == membership.gym_id,
        )
    )
    if not m_membership:
        raise HTTPException(404, "Membership not found")

    prev_paid = sum(db.scalars(
        select(Payment.amount_paid).where(
            Payment.gym_id == membership.gym_id,
            Payment.membership_id == m_membership.id,
            Payment.payment_status.in_([PaymentStatus.PAID, PaymentStatus.PARTIAL]),
        ).with_for_update()
    ).all(), Decimal("0.00"))

    total = m_membership.agreed_price
    remaining = max(Decimal("0.00"), total - prev_paid)
    if remaining == Decimal("0.00"):
        raise HTTPException(400, "This membership has no outstanding balance due")

    if data.amount_paid > remaining:
        raise HTTPException(422, f"Payment amount (₹{data.amount_paid}) exceeds outstanding balance due (₹{remaining})")
    if data.amount_paid <= 0:
        raise HTTPException(422, "Payment amount must be greater than zero")

    bal_due = remaining - data.amount_paid
    status = PaymentStatus.PAID if bal_due == Decimal("0.00") else PaymentStatus.PARTIAL

    receipt_no = data.receipt_number or generate_next_receipt_number(db, membership.gym_id)
    pay_date = data.payment_date or business_today()
    if pay_date > business_today():
        raise HTTPException(422, "Payment date cannot be in the future")

    record = Payment(
        gym_id=membership.gym_id,
        idempotency_key=idempotency_key,
        request_hash=request_hash,
        member_id=m_membership.member_id,
        membership_id=m_membership.id,
        receipt_number=receipt_no,
        amount_paid=data.amount_paid,
        total_amount=total,
        balance_due=bal_due,
        payment_method=data.payment_method,
        payment_status=status,
        transaction_reference=data.transaction_reference,
        notes=data.notes or f"Outstanding due payment for {m_membership.plan_name_snapshot}",
        collected_by_user_id=membership.user_id,
        payment_date=pay_date,
    )
    db.add(record)
    audit(db, "payment.due_collected", membership.user_id, membership.gym_id)
    commit_payment(db)
    return build_payment_read(record)


@router.get("/{payment_id}", response_model=PaymentRead)
def get_payment(
    payment_id: int,
    membership: GymAccess,
    db: Database,
):
    p = db.scalar(
        select(Payment).where(
            Payment.id == payment_id,
            member_scope(membership, Payment),
        )
    )
    if not p:
        raise HTTPException(404, "Payment record not found")
    return build_payment_read(p)


@router.get("/{payment_id}/receipt", response_model=ReceiptDetail)
def get_receipt(
    payment_id: int,
    membership: GymAccess,
    db: Database,
):
    p = db.scalar(
        select(Payment).where(
            Payment.id == payment_id,
            member_scope(membership, Payment),
        )
    )
    if not p:
        raise HTTPException(404, "Payment record not found")

    gym = p.gym or db.scalar(select(Gym).where(Gym.id == p.gym_id))
    member = p.member or db.scalar(select(Member).where(Member.id == p.member_id))
    m_membership = p.membership

    gym_snapshot = ReceiptGymSnapshot(
        id=gym.id,
        name=gym.name,
        phone=gym.phone,
        email=gym.email,
        address=gym.address,
    )
    member_snapshot = ReceiptMemberSnapshot(
        id=member.id,
        full_name=member.full_name,
        member_code=member.member_code,
        phone=member.phone,
        email=member.email,
    )

    plan_name = m_membership.plan_name_snapshot if m_membership else None
    validity = f"{m_membership.start_date} to {m_membership.end_date}" if m_membership else None
    c_name = p.collector.full_name if p.collector else None

    return ReceiptDetail(
        payment=build_payment_read(p),
        gym=gym_snapshot,
        member=member_snapshot,
        membership_plan_name=plan_name,
        validity_period=validity,
        collector_name=c_name,
    )
