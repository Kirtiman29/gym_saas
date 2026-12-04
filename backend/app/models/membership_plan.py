from datetime import datetime
from decimal import Decimal
from enum import Enum

from sqlalchemy import Boolean, CheckConstraint, DateTime, Enum as SQLEnum, ForeignKey, Index, Numeric, String, Text, UniqueConstraint, func, true
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


class DurationUnit(str, Enum):
    DAYS = "days"
    MONTHS = "months"


class MembershipPlan(Base):
    __tablename__ = "membership_plans"
    __table_args__ = (
        UniqueConstraint("gym_id", "name", name="uq_membership_plans_gym_name"),
        Index("ix_membership_plans_gym_active", "gym_id", "is_active"),
        CheckConstraint("price >= 0", name="nonnegative_price"),
        CheckConstraint("length(trim(name)) > 0", name="nonempty_name"),
        CheckConstraint("currency = 'INR'", name="inr_currency"),
        CheckConstraint(
            "(duration_unit = 'days' AND duration_value BETWEEN 1 AND 3650) OR "
            "(duration_unit = 'months' AND duration_value BETWEEN 1 AND 120)",
            name="valid_duration",
        ),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    name: Mapped[str] = mapped_column(String(100))
    description: Mapped[str | None] = mapped_column(Text)
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    currency: Mapped[str] = mapped_column(String(3), default="INR", server_default="INR")
    duration_value: Mapped[int]
    duration_unit: Mapped[DurationUnit] = mapped_column(SQLEnum(
        DurationUnit, values_callable=lambda values: [value.value for value in values],
        name="plan_duration_unit", validate_strings=True,
    ))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default=true())
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now(), onupdate=func.now())
