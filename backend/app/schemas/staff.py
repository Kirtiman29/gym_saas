from datetime import date, datetime
from pydantic import BaseModel, ConfigDict, EmailStr, Field

from app.models.gym_user import GymRole


class StaffMemberRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    gym_user_id: int
    user_id: int
    full_name: str
    email: str
    phone: str | None = None
    role: str
    is_active: bool
    is_email_verified: bool = False
    assigned_trainees_count: int = 0
    created_at: datetime


class StaffCreate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    full_name: str = Field(..., min_length=2, max_length=100)
    email: EmailStr
    phone: str | None = Field(default=None, max_length=20)
    role: GymRole = GymRole.TRAINER
    # Legacy clients may supply this; new accounts always set their own password.
    password: str | None = Field(default=None, min_length=12, max_length=128, exclude=True)


class StaffUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    role: GymRole | None = None
    is_active: bool | None = None
    phone: str | None = Field(default=None, max_length=20)


class StaffSummary(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    total_staff: int
    active_trainers: int
    active_front_desk: int
    total_assigned_trainees: int


class StaffList(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    summary: StaffSummary
    items: list[StaffMemberRead]


class AssignTrainerPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    trainer_user_id: int | None = None


class TraineeItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    member_id: int
    member_name: str
    member_code: str
    phone: str
    status: str
    plan_name: str | None = None
    joining_date: date | None = None


class TrainerTraineesList(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    trainer_user_id: int
    trainer_name: str
    trainees: list[TraineeItem]
