from datetime import date, datetime
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import (
    Date, DateTime, Enum as SQLEnum, ForeignKey, Index, Integer, String, Text, func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.member import Member
    from app.models.member_membership import MemberMembership
    from app.models.user import User


class PunchSource(str, Enum):
    DESK_MANUAL = "desk_manual"
    MEMBER_APP_QR = "member_app_qr"
    STAFF_SCAN = "staff_scan"
    BIOMETRIC = "biometric"


class AttendanceStatus(str, Enum):
    INSIDE = "inside"
    COMPLETED = "completed"
    AUTO_CHECKED_OUT = "auto_checked_out"


class MemberAttendance(Base):
    __tablename__ = "member_attendance"
    __table_args__ = (
        Index("ix_attendance_gym_date", "gym_id", "attendance_date"),
        Index("ix_attendance_gym_status", "gym_id", "status"),
        Index("ix_attendance_member_date", "member_id", "attendance_date"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    member_id: Mapped[int] = mapped_column(ForeignKey("members.id", ondelete="CASCADE"))
    membership_id: Mapped[int | None] = mapped_column(
        ForeignKey("member_memberships.id", ondelete="SET NULL"), nullable=True
    )
    check_in_time: Mapped[datetime] = mapped_column(
        DateTime, default=func.now(), server_default=func.now()
    )
    check_out_time: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    attendance_date: Mapped[date] = mapped_column(
        Date, default=date.today, server_default=func.current_date()
    )
    duration_minutes: Mapped[int | None] = mapped_column(Integer, nullable=True)
    punch_source: Mapped[PunchSource] = mapped_column(
        SQLEnum(
            PunchSource,
            name="punch_source",
            values_callable=lambda obj: [e.value for e in obj],
        ),
        default=PunchSource.DESK_MANUAL,
        server_default=PunchSource.DESK_MANUAL.value,
    )
    status: Mapped[AttendanceStatus] = mapped_column(
        SQLEnum(
            AttendanceStatus,
            name="attendance_status",
            values_callable=lambda obj: [e.value for e in obj],
        ),
        default=AttendanceStatus.INSIDE,
        server_default=AttendanceStatus.INSIDE.value,
    )
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    recorded_by_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=func.now(), server_default=func.now()
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, default=func.now(), onupdate=func.now(), server_default=func.now()
    )

    gym: Mapped["Gym"] = relationship()
    member: Mapped["Member"] = relationship()
    membership: Mapped["MemberMembership | None"] = relationship()
    recorded_by: Mapped["User | None"] = relationship()
