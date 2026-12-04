from datetime import datetime, timezone

from pydantic import BaseModel, ConfigDict, field_validator

from app.schemas.gym import GymRead


class AdminOverview(BaseModel):
    total: int
    active: int
    inactive: int
    suspended: int


class OwnerRead(BaseModel):
    id: int
    full_name: str
    email: str
    is_active: bool
    is_email_verified: bool
    membership_active: bool


class AdminGymRead(GymRead):
    owners: list[OwnerRead]


class AuditRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    actor_id: int | None
    actor_name: str | None
    gym_id: int | None
    gym_name: str | None
    event: str
    created_at: datetime

    @field_validator("created_at")
    @classmethod
    def utc_timestamp(cls, value):
        return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value


class AuditList(BaseModel):
    items: list[AuditRead]
    total: int
    offset: int
    limit: int
