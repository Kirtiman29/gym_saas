from datetime import datetime
from decimal import Decimal
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.models.membership_plan import DurationUnit

PlanName = Annotated[str, Field(min_length=1, max_length=100)]
PlanPrice = Annotated[Decimal, Field(ge=0, max_digits=10, decimal_places=2, allow_inf_nan=False)]
DurationValue = Annotated[int, Field(strict=True, ge=1, le=3650)]


class PlanCreate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    name: PlanName
    description: str | None = Field(default=None, max_length=2000)
    price: PlanPrice
    currency: Literal["INR"] = "INR"
    duration_value: DurationValue
    duration_unit: DurationUnit
    is_active: bool = Field(default=True, strict=True)

    @model_validator(mode="after")
    def validate_months(self):
        if self.duration_unit == DurationUnit.MONTHS and self.duration_value > 120:
            raise ValueError("Calendar-month duration must be between 1 and 120")
        return self


class PlanUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    name: PlanName | None = None
    description: str | None = Field(default=None, max_length=2000)
    price: PlanPrice | None = None
    duration_value: DurationValue | None = None
    duration_unit: DurationUnit | None = None
    is_active: bool | None = Field(default=None, strict=True)

    @field_validator("name", "price", "duration_value", "duration_unit", "is_active")
    @classmethod
    def disallow_null(cls, value):
        if value is None:
            raise ValueError("This field cannot be null")
        return value


class PlanRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    gym_id: int
    name: str
    description: str | None
    price: Decimal
    currency: Literal["INR"]
    duration_value: int
    duration_unit: DurationUnit
    is_active: bool
    created_at: datetime
    updated_at: datetime


class PlanList(BaseModel):
    items: list[PlanRead]
    total: int
    offset: int
    limit: int
