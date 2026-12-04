from typing import Annotated

from pydantic import BaseModel, ConfigDict, EmailStr, Field, HttpUrl, field_validator

from app.models import GymRole, GymStatus

GymName = Annotated[str, Field(min_length=1, max_length=150)]


class GymCreate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    name: GymName
    address: str | None = Field(default=None, max_length=2000)
    phone: str | None = Field(default=None, max_length=20)
    email: EmailStr | None = Field(default=None, max_length=254)


class GymUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    name: GymName | None = None
    address: str | None = Field(default=None, max_length=2000)
    phone: str | None = Field(default=None, max_length=20)
    email: EmailStr | None = Field(default=None, max_length=254)
    logo_url: HttpUrl | None = Field(default=None, max_length=2048)

    @field_validator("name")
    @classmethod
    def name_cannot_be_null(cls, value):
        if value is None:
            raise ValueError("Gym name cannot be null")
        return value


class GymRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    address: str | None
    phone: str | None
    email: str | None
    logo_url: str | None
    status: GymStatus


class GymMembershipRead(BaseModel):
    gym: GymRead
    role: GymRole


class GymStatusUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    status: GymStatus
