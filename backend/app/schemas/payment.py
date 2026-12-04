from datetime import date, datetime
from decimal import Decimal
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field

from app.models.payment import PaymentMethod, PaymentStatus

PriceDecimal = Annotated[Decimal, Field(ge=0, max_digits=10, decimal_places=2, allow_inf_nan=False)]


class PaymentCreate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    member_id: int
    membership_id: int | None = None
    amount_paid: PriceDecimal
    total_amount: PriceDecimal | None = None
    payment_method: PaymentMethod = PaymentMethod.CASH
    transaction_reference: str | None = Field(default=None, max_length=100)
    notes: str | None = Field(default=None, max_length=1000)
    receipt_number: str | None = Field(default=None, max_length=32, pattern=r"^[A-Za-z0-9\-_./]+$")
    payment_date: date | None = None


class PaymentCollectDue(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    membership_id: int
    amount_paid: PriceDecimal
    payment_method: PaymentMethod = PaymentMethod.CASH
    transaction_reference: str | None = Field(default=None, max_length=100)
    notes: str | None = Field(default=None, max_length=1000)
    receipt_number: str | None = Field(default=None, max_length=32, pattern=r"^[A-Za-z0-9\-_./]+$")
    payment_date: date | None = None


class ReceiptMemberSnapshot(BaseModel):
    id: int
    full_name: str
    member_code: str
    phone: str
    email: str | None = None


class ReceiptGymSnapshot(BaseModel):
    id: int
    name: str
    phone: str | None = None
    email: str | None = None
    address: str | None = None


class PaymentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    member_id: int
    membership_id: int | None = None
    receipt_number: str
    amount_paid: Decimal
    total_amount: Decimal
    balance_due: Decimal
    payment_method: PaymentMethod
    payment_status: PaymentStatus
    transaction_reference: str | None
    notes: str | None
    collected_by_user_id: int | None
    payment_date: date
    created_at: datetime
    updated_at: datetime

    member_name: str | None = None
    member_code: str | None = None
    plan_name: str | None = None
    collector_name: str | None = None


class ReceiptDetail(BaseModel):
    payment: PaymentRead
    gym: ReceiptGymSnapshot
    member: ReceiptMemberSnapshot
    membership_plan_name: str | None = None
    validity_period: str | None = None
    collector_name: str | None = None


class PaymentList(BaseModel):
    items: list[PaymentRead]
    total: int
    offset: int
    limit: int


class FinancialSummary(BaseModel):
    today_collection: Decimal
    this_month_collection: Decimal
    total_collected: Decimal
    total_outstanding_dues: Decimal
    by_method: dict[str, Decimal]


class DueItem(BaseModel):
    member_id: int
    member_name: str
    member_code: str
    phone: str
    membership_id: int
    plan_name: str
    agreed_price: Decimal
    total_paid: Decimal
    balance_due: Decimal
    latest_payment_date: date | None
    validity_period: str
    status: str


class DueList(BaseModel):
    items: list[DueItem]
    total_dues_amount: Decimal
    total_members_count: int
