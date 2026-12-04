from datetime import datetime
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import DateTime, Enum as SQLEnum, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym_user import GymUser


class GymStatus(str, Enum):
    ACTIVE = "active"
    INACTIVE = "inactive"
    SUSPENDED = "suspended"


class Gym(Base):
    __tablename__ = "gyms"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(150))
    address: Mapped[str | None] = mapped_column(Text)
    phone: Mapped[str | None] = mapped_column(String(20))
    email: Mapped[str | None] = mapped_column(String(254))
    logo_url: Mapped[str | None] = mapped_column(String(2048))

    user_memberships: Mapped[list["GymUser"]] = relationship(
        back_populates="gym",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )

    status: Mapped[GymStatus] = mapped_column(
        SQLEnum(
            GymStatus,
            values_callable=lambda statuses: [
                status.value for status in statuses
            ],
            name="gym_status",
            validate_strings=True,
        ),
        default=GymStatus.ACTIVE,
        server_default=GymStatus.ACTIVE.value,
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now()
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime,
        server_default=func.now(),
        onupdate=func.now(),
    )
