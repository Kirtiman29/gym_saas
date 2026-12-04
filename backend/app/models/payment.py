from datetime import date, datetime
from decimal import Decimal
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import (
    CheckConstraint, Date, DateTime, Enum as SQLEnum, ForeignKey, Index,
    Numeric, String, Text, UniqueConstraint, func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.member import Member
    from app.models.member_membership import MemberMembership
    from app.models.user import User


class PaymentMethod(str, Enum):
    CASH = "cash"
    UPI = "upi"
    CARD = "card"
    BANK_TRANSFER = "bank_transfer"
    CHEQUE = "cheque"
    OTHER = "other"


class PaymentStatus(str, Enum):
    PAID = "paid"
    PARTIAL = "partial"
    PENDING = "pending"
    REFUNDED = "refunded"


class Payment(Base):
    __tablename__ = "payments"
    __table_args__ = (
        UniqueConstraint("gym_id", "receipt_number", name="uq_payments_gym_receipt"),
        UniqueConstraint("gym_id", "idempotency_key", name="uq_payments_gym_request"),
        Index("ix_payments_gym_date", "gym_id", "payment_date"),
        Index("ix_payments_member", "gym_id", "member_id"),
        Index("ix_payments_membership", "membership_id"),
        Index("ix_payments_status", "gym_id", "payment_status"),
        CheckConstraint("amount_paid >= 0", name="nonnegative_amount_paid"),
        CheckConstraint("total_amount >= 0", name="nonnegative_total_amount"),
        CheckConstraint("balance_due >= 0", name="nonnegative_balance_due"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    member_id: Mapped[int] = mapped_column(ForeignKey("members.id", ondelete="CASCADE"))
    membership_id: Mapped[int | None] = mapped_column(
        ForeignKey("member_memberships.id", ondelete="SET NULL"), nullable=True
    )
    idempotency_key: Mapped[str | None] = mapped_column(String(64), nullable=True)
    request_hash: Mapped[str | None] = mapped_column(String(64), nullable=True)
    receipt_number: Mapped[str] = mapped_column(String(32))
    amount_paid: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    total_amount: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    balance_due: Mapped[Decimal] = mapped_column(
        Numeric(10, 2), default=Decimal("0.00"), server_default="0.00"
    )
    payment_method: Mapped[PaymentMethod] = mapped_column(
        SQLEnum(
            PaymentMethod,
            values_callable=lambda v: [x.value for x in v],
            name="payment_method",
            validate_strings=True,
        ),
        default=PaymentMethod.CASH,
        server_default=PaymentMethod.CASH.value,
    )
    payment_status: Mapped[PaymentStatus] = mapped_column(
        SQLEnum(
            PaymentStatus,
            values_callable=lambda v: [x.value for x in v],
            name="payment_status",
            validate_strings=True,
        ),
        default=PaymentStatus.PAID,
        server_default=PaymentStatus.PAID.value,
    )
    transaction_reference: Mapped[str | None] = mapped_column(String(100), nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    collected_by_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    payment_date: Mapped[date] = mapped_column(Date, server_default=func.current_date())
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    gym: Mapped["Gym"] = relationship(lazy="joined")
    member: Mapped["Member"] = relationship(lazy="joined")
    membership: Mapped["MemberMembership | None"] = relationship(lazy="joined")
    collector: Mapped["User | None"] = relationship(lazy="joined")
