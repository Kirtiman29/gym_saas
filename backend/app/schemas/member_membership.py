from datetime import date, datetime
from decimal import Decimal
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, computed_field, model_validator

from app.models.member_membership import MembershipStatus

PriceDecimal = Annotated[Decimal, Field(ge=0, max_digits=10, decimal_places=2, allow_inf_nan=False)]


class MembershipAssign(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    member_id: int
    plan_id: int
    agreed_price: PriceDecimal | None = None
    start_date: date | None = None
    end_date: date | None = None
    notes: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def validate_dates(self):
        if self.start_date and self.end_date and self.end_date < self.start_date:
            raise ValueError("End date cannot be earlier than start date")
        return self


class MembershipRenew(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    plan_id: int | None = None
    agreed_price: PriceDecimal | None = None
    start_date: date | None = None
    end_date: date | None = None
    notes: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def validate_dates(self):
        if self.start_date and self.end_date and self.end_date < self.start_date:
            raise ValueError("End date cannot be earlier than start date")
        return self


class MembershipFreeze(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    reason: str | None = Field(default=None, max_length=255)


class MembershipCancel(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    reason: str | None = Field(default=None, max_length=255)


class MembershipRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    member_id: int
    plan_id: int | None
    plan_name_snapshot: str
    agreed_price: Decimal
    currency: str
    start_date: date
    end_date: date
    status: MembershipStatus
    frozen_at: date | None
    freeze_reason: str | None
    cancellation_reason: str | None
    notes: str | None
    created_at: datetime
    updated_at: datetime

    @computed_field
    def days_remaining(self) -> int:
        today = date.today()
        if self.status in (MembershipStatus.CANCELLED, MembershipStatus.FROZEN):
            return 0
        if today > self.end_date:
            return 0
        if today < self.start_date:
            return (self.end_date - self.start_date).days + 1
        return (self.end_date - today).days + 1

    @computed_field
    def is_expiring_soon(self) -> bool:
        if self.status != MembershipStatus.ACTIVE:
            return False
        today = date.today()
        return 0 <= (self.end_date - today).days <= 7


class MembershipList(BaseModel):
    items: list[MembershipRead]
    total: int
    offset: int
    limit: int


class ExpiringSummary(BaseModel):
    expiring_7_days: int
    expiring_15_days: int
    expiring_30_days: int
