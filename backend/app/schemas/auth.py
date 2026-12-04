from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, SecretStr, field_validator

from app.schemas.gym import GymCreate, GymRead

Password = Annotated[SecretStr, Field(min_length=12, max_length=128)]
OpaqueToken = Annotated[SecretStr, Field(min_length=32, max_length=256)]


class StrictInput(BaseModel):
    model_config = ConfigDict(extra="forbid")


class EmailInput(StrictInput):
    email: EmailStr = Field(max_length=254)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, value):
        return str(value).lower()


class RegisterRequest(EmailInput):
    full_name: str = Field(min_length=1, max_length=100)
    password: Password
    gym: GymCreate

    @field_validator("full_name")
    @classmethod
    def clean_name(cls, value):
        value = value.strip()
        if not value:
            raise ValueError("Name cannot be blank")
        return value


class LoginRequest(EmailInput):
    password: SecretStr = Field(min_length=1, max_length=128)


class RefreshRequest(StrictInput):
    refresh_token: OpaqueToken


class TokenRequest(StrictInput):
    token: OpaqueToken


class ResetPasswordRequest(TokenRequest):
    new_password: Password


class Message(BaseModel):
    message: str


class UserRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    full_name: str
    email: str
    is_active: bool
    is_email_verified: bool
    is_platform_admin: bool


class RegistrationRead(BaseModel):
    user: UserRead
    gym: GymRead
    message: str


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: Literal["bearer"] = "bearer"
    expires_in: int
