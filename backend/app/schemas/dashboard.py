from datetime import date, datetime
from decimal import Decimal
from pydantic import BaseModel, ConfigDict
from app.schemas.utc import UTCModel


class DashboardKPIs(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    today_checkins: int
    currently_on_floor: int
    crowd_level: str  # low, moderate, high, peak
    today_collection: Decimal
    this_month_collection: Decimal
    total_active_members: int
    total_members: int
    expiring_soon_count: int
    total_dues_amount: Decimal
    absentee_count: int


class DashboardLiveFloorItem(UTCModel):
    model_config = ConfigDict(from_attributes=True)

    attendance_id: int
    member_id: int
    member_name: str
    member_code: str
    member_photo_url: str | None = None
    check_in_time: datetime
    minutes_inside: int
    plan_name: str | None = None


class DashboardExpiringItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    membership_id: int
    member_id: int
    member_name: str
    member_code: str
    phone: str
    plan_name: str
    end_date: date
    days_remaining: int


class DashboardDueItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    membership_id: int
    member_id: int
    member_name: str
    member_code: str
    phone: str
    plan_name: str
    agreed_price: Decimal
    total_paid: Decimal
    balance_due: Decimal


class DashboardAbsenteeItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    member_id: int
    member_name: str
    member_code: str
    phone: str
    last_visit_date: date | None = None
    days_since_last_visit: int | None = None


class DashboardActivityItem(UTCModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    activity_type: str  # 'check_in', 'check_out', 'payment', 'member_joined'
    timestamp: datetime
    title: str
    description: str
    member_name: str | None = None
    member_code: str | None = None
    amount: Decimal | None = None


class DashboardOverviewRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    gym_id: int
    gym_name: str
    kpis: DashboardKPIs
    live_floor: list[DashboardLiveFloorItem]
    expiring_soon: list[DashboardExpiringItem]
    pending_dues: list[DashboardDueItem]
    absentees: list[DashboardAbsenteeItem]
    recent_activity: list[DashboardActivityItem]
