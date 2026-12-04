import os
import unittest
from datetime import date, timedelta
from decimal import Decimal
from uuid import uuid4

from fastapi.testclient import TestClient
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.db.session import get_db
from app.main import app
from app.models import (
    AuditLog, AuthSession, DurationUnit, Gym, GymRole, GymUser, Member,
    MemberMembership, MembershipPlan, MembershipStatus, Payment, PaymentMethod,
    PaymentStatus, User,
)
from app.schemas.payment import PaymentCollectDue, PaymentCreate, PaymentRead


class PaymentSchemaTests(unittest.TestCase):
    def test_payment_create_valid(self):
        p = PaymentCreate(
            member_id=1,
            amount_paid=Decimal("2500.00"),
            payment_method=PaymentMethod.UPI,
            transaction_reference="UPI1234567890",
        )
        self.assertEqual(p.amount_paid, Decimal("2500.00"))
        self.assertEqual(p.payment_method, PaymentMethod.UPI)

    def test_negative_amount_rejected(self):
        with self.assertRaises(ValidationError):
            PaymentCreate(member_id=1, amount_paid=Decimal("-100.00"))


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class PaymentAPITests(unittest.TestCase):
    def setUp(self):
        from app.db.session import engine

        connection = engine.connect()
        self.addCleanup(connection.close)
        transaction = connection.begin()
        self.addCleanup(transaction.rollback)
        self.db = Session(bind=connection, join_transaction_mode="create_savepoint", expire_on_commit=False)
        self.addCleanup(self.db.close)

        def override_db():
            try:
                yield self.db
            finally:
                self.db.rollback()

        app.dependency_overrides[get_db] = override_db
        self.addCleanup(app.dependency_overrides.clear)

        owner = User(full_name="Payment Owner", email=f"owner-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        staff = User(full_name="Payment Staff", email=f"staff-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        trainer = User(full_name="Payment Trainer", email=f"trainer-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        gyms = [Gym(name="Titan Gym A", phone="9876500001", email="titan@gym.com", address="Bandra, Mumbai"), Gym(name="Titan Gym B")]

        self.db.add_all([owner, staff, trainer, *gyms])
        self.db.flush()

        self.owner_id = owner.id
        self.staff_id = staff.id
        self.trainer_id = trainer.id
        self.gid, self.other_gid = [gym.id for gym in gyms]

        self.db.add_all([
            GymUser(user_id=owner.id, gym_id=self.gid, role=GymRole.OWNER),
            GymUser(user_id=staff.id, gym_id=self.gid, role=GymRole.STAFF),
            GymUser(user_id=trainer.id, gym_id=self.gid, role=GymRole.TRAINER),
            GymUser(user_id=owner.id, gym_id=self.other_gid, role=GymRole.OWNER),
        ])

        # Create members
        self.member1 = Member(gym_id=self.gid, full_name="Aman Verma", phone="9999900011", member_code="MEM-001")
        self.member2 = Member(gym_id=self.gid, full_name="Pooja Sharma", phone="9999900012", member_code="MEM-002")
        self.other_member = Member(gym_id=self.other_gid, full_name="Other Member", phone="9999900013", member_code="MEM-101")

        # Create membership plan
        self.plan = MembershipPlan(
            gym_id=self.gid,
            name="Quarterly Gold",
            duration_unit=DurationUnit.MONTHS,
            duration_value=3,
            price=Decimal("6000.00"),
            currency="INR",
            is_active=True,
        )
        self.db.add_all([self.member1, self.member2, self.other_member, self.plan])
        self.db.flush()

        # Create active membership for member1 (₹6000)
        today = date.today()
        self.m1 = MemberMembership(
            gym_id=self.gid,
            member_id=self.member1.id,
            plan_id=self.plan.id,
            plan_name_snapshot=self.plan.name,
            agreed_price=Decimal("6000.00"),
            currency="INR",
            start_date=today,
            end_date=today + timedelta(days=90),
            status=MembershipStatus.ACTIVE,
        )
        self.db.add(self.m1)
        self.db.flush()

        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=owner.id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()

        self.client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(owner.id, session_id)}"})
        self.client.event_hooks['request'].append(lambda request: request.headers.setdefault('Idempotency-Key', uuid4().hex))
        self.addCleanup(self.client.close)
        self.base_url = f"/api/v1/gyms/{self.gid}/payments"

    def test_record_full_payment_with_auto_receipt(self):
        payload = {
            "member_id": self.member1.id,
            "membership_id": self.m1.id,
            "amount_paid": "6000.00",
            "payment_method": "upi",
            "transaction_reference": "UPI987654321",
            "notes": "Full payment received",
        }
        res = self.client.post(self.base_url, json=payload)
        self.assertEqual(res.status_code, 201)
        data = res.json()
        self.assertEqual(data["receipt_number"], "REC-0001")
        self.assertEqual(float(data["amount_paid"]), 6000.0)
        self.assertEqual(float(data["balance_due"]), 0.0)
        self.assertEqual(data["payment_status"], "paid")
        self.assertEqual(data["member_name"], "Aman Verma")
        self.assertEqual(data["plan_name"], "Quarterly Gold")

    def test_record_partial_payment_and_collect_remaining_due(self):
        # 1. First partial payment: ₹3,500 out of ₹6,000
        payload1 = {
            "member_id": self.member1.id,
            "membership_id": self.m1.id,
            "amount_paid": "3500.00",
            "payment_method": "cash",
            "notes": "Initial deposit",
        }
        res1 = self.client.post(self.base_url, json=payload1)
        self.assertEqual(res1.status_code, 201)
        d1 = res1.json()
        self.assertEqual(d1["receipt_number"], "REC-0001")
        self.assertEqual(float(d1["amount_paid"]), 3500.0)
        self.assertEqual(float(d1["balance_due"]), 2500.0)
        self.assertEqual(d1["payment_status"], "partial")

        # 2. Check dues list - member1 should appear with ₹2,500 due
        dues_res = self.client.get(f"{self.base_url}/dues/list")
        self.assertEqual(dues_res.status_code, 200)
        dues_data = dues_res.json()
        self.assertEqual(dues_data["total_members_count"], 1)
        self.assertEqual(float(dues_data["total_dues_amount"]), 2500.0)
        self.assertEqual(dues_data["items"][0]["member_name"], "Aman Verma")
        self.assertEqual(float(dues_data["items"][0]["balance_due"]), 2500.0)

        # 3. Collect remaining due of ₹2,500
        collect_payload = {
            "membership_id": self.m1.id,
            "amount_paid": "2500.00",
            "payment_method": "upi",
            "transaction_reference": "UPI555666777",
            "notes": "Remaining dues cleared",
        }
        res2 = self.client.post(f"{self.base_url}/collect-due", json=collect_payload)
        self.assertEqual(res2.status_code, 201)
        d2 = res2.json()
        self.assertEqual(d2["receipt_number"], "REC-0002")
        self.assertEqual(float(d2["amount_paid"]), 2500.0)
        self.assertEqual(float(d2["balance_due"]), 0.0)
        self.assertEqual(d2["payment_status"], "paid")

        # 4. Check dues list again - should now be empty (0 dues)
        dues_res2 = self.client.get(f"{self.base_url}/dues/list")
        self.assertEqual(dues_res2.status_code, 200)
        self.assertEqual(dues_res2.json()["total_members_count"], 0)

    def test_overpay_due_rejected(self):
        # Pay ₹5,000 on ₹6,000 plan -> balance is ₹1,000
        self.client.post(
            self.base_url,
            json={"member_id": self.member1.id, "membership_id": self.m1.id, "amount_paid": "5000.00"},
        )
        # Attempt to collect ₹1,500 due when only ₹1,000 is remaining
        res = self.client.post(
            f"{self.base_url}/collect-due",
            json={"membership_id": self.m1.id, "amount_paid": "1500.00"},
        )
        self.assertEqual(res.status_code, 422)
        self.assertIn("exceeds outstanding balance due", res.json()["detail"])

    def test_receipt_details_and_snapshots(self):
        pay_res = self.client.post(
            self.base_url,
            json={
                "member_id": self.member1.id,
                "membership_id": self.m1.id,
                "amount_paid": "4000.00",
                "payment_method": "card",
                "transaction_reference": "AUTH-7890",
            },
        )
        pay_id = pay_res.json()["id"]

        receipt_res = self.client.get(f"{self.base_url}/{pay_id}/receipt")
        self.assertEqual(receipt_res.status_code, 200)
        data = receipt_res.json()
        self.assertEqual(data["gym"]["name"], "Titan Gym A")
        self.assertEqual(data["member"]["full_name"], "Aman Verma")
        self.assertEqual(data["member"]["member_code"], "MEM-001")
        self.assertEqual(data["membership_plan_name"], "Quarterly Gold")
        self.assertIn("to", data["validity_period"])
        self.assertEqual(float(data["payment"]["amount_paid"]), 4000.0)
        self.assertEqual(float(data["payment"]["balance_due"]), 2000.0)

    def test_financial_summary_analytics(self):
        # 1. Cash payment: ₹2,000
        self.client.post(
            self.base_url,
            json={"member_id": self.member1.id, "membership_id": self.m1.id, "amount_paid": "2000.00", "payment_method": "cash"},
        )
        # 2. UPI payment: ₹3,000
        self.client.post(
            self.base_url,
            json={"member_id": self.member1.id, "membership_id": self.m1.id, "amount_paid": "3000.00", "payment_method": "upi"},
        )

        res = self.client.get(f"{self.base_url}/analytics/summary")
        self.assertEqual(res.status_code, 200)
        summary = res.json()
        self.assertEqual(float(summary["today_collection"]), 5000.0)
        self.assertEqual(float(summary["this_month_collection"]), 5000.0)
        self.assertEqual(float(summary["total_collected"]), 5000.0)
        self.assertEqual(float(summary["total_outstanding_dues"]), 1000.0)  # 6000 - 5000 = 1000
        self.assertEqual(float(summary["by_method"]["cash"]), 2000.0)
        self.assertEqual(float(summary["by_method"]["upi"]), 3000.0)

    def test_custom_receipt_number_uniqueness(self):
        # Custom receipt number
        res1 = self.client.post(
            self.base_url,
            json={"member_id": self.member1.id, "amount_paid": "500.00", "receipt_number": "BOOK-101"},
        )
        self.assertEqual(res1.status_code, 201)
        self.assertEqual(res1.json()["receipt_number"], "BOOK-101")

        # Duplicate receipt number in same gym should fail with 409
        res2 = self.client.post(
            self.base_url,
            json={"member_id": self.member1.id, "amount_paid": "500.00", "receipt_number": "BOOK-101"},
        )
        self.assertEqual(res2.status_code, 409)

    def test_multi_tenant_isolation(self):
        # Cannot record payment for other gym's member
        res = self.client.post(
            self.base_url,
            json={"member_id": self.other_member.id, "amount_paid": "1000.00"},
        )
        self.assertEqual(res.status_code, 404)

        # Record payment in gym A
        p = self.client.post(
            self.base_url,
            json={"member_id": self.member1.id, "amount_paid": "1000.00"},
        ).json()

        # Cannot view that payment via gym B
        res_other = self.client.get(f"/api/v1/gyms/{self.other_gid}/payments/{p['id']}")
        self.assertEqual(res_other.status_code, 404)

    def test_trainer_forbidden_from_recording_payments(self):
        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=self.trainer_id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()

        trainer_client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(self.trainer_id, session_id)}"})
        self.addCleanup(trainer_client.close)

        res = trainer_client.post(
            self.base_url,
            json={"member_id": self.member1.id, "amount_paid": "1000.00"},
        )
        self.assertEqual(res.status_code, 403)
