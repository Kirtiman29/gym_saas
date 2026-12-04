from datetime import date, datetime
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import (
    CheckConstraint, Date, DateTime, Enum as SQLEnum, ForeignKey, Index,
    String, Text, UniqueConstraint, func
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.user import User


class MemberStatus(str, Enum):
    ACTIVE = "active"
    INACTIVE = "inactive"
    BLOCKED = "blocked"


class Gender(str, Enum):
    MALE = "male"
    FEMALE = "female"
    OTHER = "other"


class Member(Base):
    __tablename__ = "members"
    __table_args__ = (
        UniqueConstraint("gym_id", "member_code", name="uq_members_gym_member_code"),
        Index("ix_members_gym_status", "gym_id", "status"),
        Index("ix_members_gym_phone", "gym_id", "phone"),
        CheckConstraint("length(trim(full_name)) > 0", name="nonempty_member_name"),
        CheckConstraint("length(trim(member_code)) > 0", name="nonempty_member_code"),
        CheckConstraint("length(trim(phone)) >= 7", name="valid_member_phone"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True
    )
    member_code: Mapped[str] = mapped_column(String(32))
    full_name: Mapped[str] = mapped_column(String(100))
    phone: Mapped[str] = mapped_column(String(20))
    email: Mapped[str | None] = mapped_column(String(254), nullable=True)
    gender: Mapped[Gender | None] = mapped_column(
        SQLEnum(
            Gender,
            values_callable=lambda values: [value.value for value in values],
            name="member_gender",
            validate_strings=True,
        ),
        nullable=True,
    )
    date_of_birth: Mapped[date | None] = mapped_column(Date, nullable=True)
    joining_date: Mapped[date] = mapped_column(Date, server_default=func.current_date())
    emergency_contact_name: Mapped[str | None] = mapped_column(String(100), nullable=True)
    emergency_contact_phone: Mapped[str | None] = mapped_column(String(20), nullable=True)
    address: Mapped[str | None] = mapped_column(Text, nullable=True)
    photo_url: Mapped[str | None] = mapped_column(String(2048), nullable=True)
    status: Mapped[MemberStatus] = mapped_column(
        SQLEnum(
            MemberStatus,
            values_callable=lambda values: [value.value for value in values],
            name="member_status",
            validate_strings=True,
        ),
        default=MemberStatus.ACTIVE,
        server_default=MemberStatus.ACTIVE.value,
    )
    assigned_trainer_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True
    )
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now(), onupdate=func.now())

    assigned_trainer: Mapped["User | None"] = relationship(foreign_keys=[assigned_trainer_id])

    @property
    def assigned_trainer_name(self) -> str | None:
        return self.assigned_trainer.full_name if self.assigned_trainer else None
