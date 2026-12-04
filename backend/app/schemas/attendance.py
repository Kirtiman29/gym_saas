from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.models.attendance import AttendanceStatus, PunchSource
from app.schemas.utc import UTCModel


class AttendancePunchIn(BaseModel):
    qr_token: str | None = Field(default=None, max_length=1024)
    member_id: int | None = None
    member_code: str | None = Field(default=None, max_length=32)
    phone: str | None = Field(default=None, max_length=20)
    punch_source: PunchSource = PunchSource.DESK_MANUAL
    notes: str | None = Field(default=None, max_length=500)


class AttendancePunchOut(BaseModel):
    notes: str | None = Field(default=None, max_length=500)


class AttendanceQuickToggle(BaseModel):
    qr_token: str | None = Field(default=None, max_length=1024)
    member_id: int | None = None
    member_code: str | None = Field(default=None, max_length=32)
    phone: str | None = Field(default=None, max_length=20)
    punch_source: PunchSource = PunchSource.DESK_MANUAL
    notes: str | None = Field(default=None, max_length=500)


class AttendanceRead(UTCModel):
    id: int
    gym_id: int
    member_id: int
    membership_id: int | None = None
    check_in_time: datetime
    check_out_time: datetime | None = None
    attendance_date: date
    duration_minutes: int | None = None
    punch_source: PunchSource
    status: AttendanceStatus
    notes: str | None = None
    recorded_by_user_id: int | None = None
    created_at: datetime
    updated_at: datetime

    # Enriched presentation fields
    member_name: str
    member_code: str
    member_phone: str | None = None
    member_photo_url: str | None = None
    plan_name: str | None = None
    recorder_name: str | None = None
    membership_status: str | None = None
    membership_days_remaining: int | None = None
    membership_is_expiring_soon: bool = False
    balance_due: Decimal = Decimal("0.00")

    model_config = ConfigDict(from_attributes=True)


class LiveFloorRosterItem(UTCModel):
    attendance_id: int
    member_id: int
    member_name: str
    member_code: str
    member_phone: str | None = None
    member_photo_url: str | None = None
    check_in_time: datetime
    minutes_inside: int
    plan_name: str | None = None
    membership_status: str | None = None
    membership_is_expiring_soon: bool = False
    balance_due: Decimal = Decimal("0.00")
    punch_source: PunchSource = PunchSource.DESK_MANUAL


class LiveFloorSummary(BaseModel):
    currently_inside_count: int
    crowd_level: Literal["low", "moderate", "high", "peak"]
    items: list[LiveFloorRosterItem]


class AttendanceAnalyticsSummary(BaseModel):
    today_checkins: int
    currently_on_floor: int
    avg_duration_minutes: int
    month_total_visits: int
    absentee_7_days_count: int
    peak_hours_description: str | None = None


class AbsenteeMemberItem(BaseModel):
    member_id: int
    member_name: str
    member_code: str
    phone: str
    email: str | None = None
    photo_url: str | None = None
    plan_name: str | None = None
    membership_status: str | None = None
    days_since_last_visit: int | None = None
    last_visit_date: date | None = None


class AttendanceList(BaseModel):
    items: list[AttendanceRead]
    total: int
    offset: int
    limit: int


class MemberAttendanceStats(UTCModel):
    member_id: int
    total_visits_lifetime: int
    visits_this_month: int
    current_streak_days: int
    last_visit_at: datetime | None = None
    avg_duration_minutes: int = 0
    recent_history: list[AttendanceRead] = []


class MemberDigitalPass(BaseModel):
    member_id: int
    member_code: str
    full_name: str
    photo_url: str | None = None
    gym_name: str
    gym_logo_url: str | None = None
    plan_name: str | None = None
    membership_status: str | None = None
    valid_until: date | None = None
    qr_data: str
    qr_image: str
    balance_due: Decimal = Decimal("0.00")
