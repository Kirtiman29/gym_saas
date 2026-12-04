from datetime import date, datetime
from decimal import Decimal
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import (
    CheckConstraint, Date, DateTime, Enum as SQLEnum, ForeignKey, Index,
    Numeric, String, Text, func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.member import Member
    from app.models.membership_plan import MembershipPlan


class MembershipStatus(str, Enum):
    ACTIVE = "active"
    UPCOMING = "upcoming"
    EXPIRED = "expired"
    FROZEN = "frozen"
    CANCELLED = "cancelled"


class MemberMembership(Base):
    __tablename__ = "member_memberships"
    __table_args__ = (
        Index("ix_member_memberships_gym_status", "gym_id", "status"),
        Index("ix_member_memberships_member", "member_id"),
        Index("ix_member_memberships_expiry", "gym_id", "end_date", "status"),
        CheckConstraint("agreed_price >= 0", name="nonnegative_price"),
        CheckConstraint("end_date >= start_date", name="valid_date_range"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    member_id: Mapped[int] = mapped_column(ForeignKey("members.id", ondelete="CASCADE"))
    plan_id: Mapped[int | None] = mapped_column(
        ForeignKey("membership_plans.id", ondelete="SET NULL"), nullable=True
    )
    plan_name_snapshot: Mapped[str] = mapped_column(String(100))
    agreed_price: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    currency: Mapped[str] = mapped_column(String(3), default="INR", server_default="INR")
    start_date: Mapped[date] = mapped_column(Date)
    end_date: Mapped[date] = mapped_column(Date)
    status: Mapped[MembershipStatus] = mapped_column(
        SQLEnum(
            MembershipStatus,
            values_callable=lambda v: [x.value for x in v],
            name="membership_status",
            validate_strings=True,
        ),
        default=MembershipStatus.ACTIVE,
        server_default=MembershipStatus.ACTIVE.value,
    )
    frozen_at: Mapped[date | None] = mapped_column(Date, nullable=True)
    freeze_reason: Mapped[str | None] = mapped_column(String(255), nullable=True)
    cancellation_reason: Mapped[str | None] = mapped_column(String(255), nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    gym: Mapped["Gym"] = relationship()
    member: Mapped["Member"] = relationship()
    plan: Mapped["MembershipPlan | None"] = relationship()
