from datetime import datetime
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import (
    Boolean, String, DateTime, Enum as SQLEnum, ForeignKey, UniqueConstraint, func, true,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.user import User


class GymRole(str, Enum):
    OWNER = "owner"
    TRAINER = "trainer"
    STAFF = "staff"
    MEMBER = "member"


class GymUser(Base):
    __tablename__ = "gym_users"
    __table_args__ = (
        UniqueConstraint("gym_id", "user_id", name="uq_gym_users_gym_id_user_id"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"),
    )
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True,
    )
    phone: Mapped[str | None] = mapped_column(String(20), nullable=True)
    role: Mapped[GymRole] = mapped_column(
        SQLEnum(
            GymRole,
            values_callable=lambda roles: [role.value for role in roles],
            name="gym_role",
            validate_strings=True,
        ),
        default=GymRole.MEMBER,
        server_default=GymRole.MEMBER.value,
    )
    is_active: Mapped[bool] = mapped_column(
        Boolean, default=True, server_default=true(),
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(),
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now(),
    )

    user: Mapped["User"] = relationship(back_populates="gym_memberships")
    gym: Mapped["Gym"] = relationship(back_populates="user_memberships")
