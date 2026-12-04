from datetime import date
from decimal import Decimal
from pydantic import BaseModel, ConfigDict


class DailyCollectionItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    date: date
    amount: Decimal
    count: int


class PaymentMethodBreakdownItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    method: str
    label: str
    amount: Decimal
    count: int
    percentage: float


class ReportTransactionItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    receipt_number: str
    payment_date: date
    member_name: str
    member_code: str
    amount_paid: Decimal
    total_amount: Decimal
    balance_due: Decimal
    payment_method: str
    payment_status: str
    notes: str | None = None


class FinancialReportRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    start_date: date
    end_date: date
    total_collected: Decimal
    total_transactions: int
    total_outstanding_dues: Decimal
    defaulters_count: int
    average_transaction_value: Decimal
    by_payment_method: list[PaymentMethodBreakdownItem]
    daily_collections: list[DailyCollectionItem]
    recent_transactions: list[ReportTransactionItem]


class PlanDistributionItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    plan_name: str
    active_count: int
    total_assigned: int
    revenue_generated: Decimal


class ExpiringMemberItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    member_id: int
    member_name: str
    member_code: str
    phone: str
    plan_name: str
    end_date: date
    days_remaining: int
    status: str


class MembershipsReportRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    start_date: date
    end_date: date
    total_members: int
    new_registrations: int
    active_members: int
    inactive_members: int
    expiring_in_7_days: int
    expiring_in_30_days: int
    expired_count: int
    plan_distribution: list[PlanDistributionItem]
    expiring_members: list[ExpiringMemberItem]


class HourlyDistributionItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    hour: int
    label: str
    checkin_count: int
    percentage: float


class DailyAttendanceItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    date: date
    checkins: int
    unique_members: int


class AttendanceReportRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    start_date: date
    end_date: date
    total_checkins: int
    unique_members_attended: int
    average_daily_footfall: float
    average_duration_minutes: float
    busiest_hour: str
    busiest_day: str | None
    hourly_distribution: list[HourlyDistributionItem]
    daily_attendance: list[DailyAttendanceItem]


class DueReportItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    member_id: int
    member_name: str
    member_code: str
    phone: str
    membership_id: int | None
    plan_name: str
    total_amount: Decimal
    amount_paid: Decimal
    balance_due: Decimal
    last_payment_date: date | None


class DuesReportRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    total_dues_amount: Decimal
    defaulters_count: int
    items: list[DueReportItem]
