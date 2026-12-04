from datetime import date, datetime
import re
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.models.member import Gender, MemberStatus

MemberCode = Annotated[str, Field(min_length=1, max_length=32, pattern=r"^[A-Za-z0-9\-_.]+$")]
MemberName = Annotated[str, Field(min_length=1, max_length=100)]
MemberPhone = Annotated[str, Field(min_length=7, max_length=20, pattern=r"^\+?[0-9\s\-()]{7,20}$")]
MemberEmail = Annotated[str, Field(max_length=254, pattern=r"^[^@\s]+@[^@\s]+\.[^@\s]+$")]


class MemberCreate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    full_name: MemberName
    phone: MemberPhone
    email: MemberEmail | None = None
    gender: Gender | None = None
    date_of_birth: date | None = None
    joining_date: date | None = None
    emergency_contact_name: str | None = Field(default=None, max_length=100)
    emergency_contact_phone: str | None = Field(default=None, max_length=20)
    address: str | None = Field(default=None, max_length=1000)
    notes: str | None = Field(default=None, max_length=2000)
    member_code: MemberCode | None = None
    status: MemberStatus = MemberStatus.ACTIVE
    assigned_trainer_id: int | None = None

    @field_validator("emergency_contact_phone")
    @classmethod
    def validate_emergency_phone(cls, v: str | None) -> str | None:
        if v is not None and v != "":
            if not re.match(r"^\+?[0-9\s\-()]{7,20}$", v):
                raise ValueError("Invalid emergency contact phone format")
        return v or None

    @model_validator(mode="after")
    def validate_dates(self):
        today = date.today()
        if self.date_of_birth is not None:
            if self.date_of_birth >= today:
                raise ValueError("Date of birth must be in the past")
            if self.date_of_birth.year < 1900:
                raise ValueError("Date of birth cannot be before year 1900")
        if self.joining_date is not None:
            if (self.joining_date - today).days > 365:
                raise ValueError("Joining date cannot be more than 1 year in the future")
        return self


class MemberUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    full_name: MemberName | None = None
    phone: MemberPhone | None = None
    email: MemberEmail | None = None
    gender: Gender | None = None
    date_of_birth: date | None = None
    joining_date: date | None = None
    emergency_contact_name: str | None = Field(default=None, max_length=100)
    emergency_contact_phone: str | None = Field(default=None, max_length=20)
    address: str | None = Field(default=None, max_length=1000)
    notes: str | None = Field(default=None, max_length=2000)
    member_code: MemberCode | None = None
    status: MemberStatus | None = None
    assigned_trainer_id: int | None = None

    @field_validator("full_name", "phone", "member_code", "status", "joining_date")
    @classmethod
    def disallow_null(cls, value):
        if value is None:
            raise ValueError("This field cannot be set to null")
        return value

    @field_validator("emergency_contact_phone")
    @classmethod
    def validate_emergency_phone(cls, v: str | None) -> str | None:
        if v is not None and v != "":
            if not re.match(r"^\+?[0-9\s\-()]{7,20}$", v):
                raise ValueError("Invalid emergency contact phone format")
        return v or None

    @model_validator(mode="after")
    def validate_dates(self):
        today = date.today()
        if self.date_of_birth is not None:
            if self.date_of_birth >= today:
                raise ValueError("Date of birth must be in the past")
            if self.date_of_birth.year < 1900:
                raise ValueError("Date of birth cannot be before year 1900")
        if self.joining_date is not None:
            if (self.joining_date - today).days > 365:
                raise ValueError("Joining date cannot be more than 1 year in the future")
        return self


class MemberRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    user_id: int | None
    member_code: str
    full_name: str
    phone: str
    email: str | None
    gender: Gender | None
    date_of_birth: date | None
    joining_date: date
    emergency_contact_name: str | None
    emergency_contact_phone: str | None
    address: str | None
    photo_url: str | None
    status: MemberStatus
    assigned_trainer_id: int | None = None
    assigned_trainer_name: str | None = None
    notes: str | None
    created_at: datetime
    updated_at: datetime


class MemberStats(BaseModel):
    total: int
    active: int
    inactive: int
    blocked: int
    expiring_soon: int = 0


class MemberList(BaseModel):
    items: list[MemberRead]
    total: int
    offset: int
    limit: int
    stats: MemberStats


class LinkUserAccount(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    email: MemberEmail
