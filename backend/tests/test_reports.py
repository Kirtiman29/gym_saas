import os
import unittest
from datetime import date, datetime, timedelta
from decimal import Decimal
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.db.session import get_db
from app.main import app
from app.models import (
    AttendanceStatus,
    AuthSession,
    DurationUnit,
    Gym,
    GymRole,
    GymUser,
    Member,
    MemberAttendance,
    MemberMembership,
    MembershipPlan,
    MembershipStatus,
    Payment,
    PaymentMethod,
    PaymentStatus,
    PunchSource,
    User,
)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class ReportsAPITests(unittest.TestCase):
    def setUp(self):
        from app.db.session import engine

        connection = engine.connect()
        self.addCleanup(connection.close)
        transaction = connection.begin()
        self.addCleanup(transaction.rollback)
        self.db = Session(
            bind=connection,
            join_transaction_mode="create_savepoint",
            expire_on_commit=False,
        )
        self.addCleanup(self.db.close)

        def override_db():
            try:
                yield self.db
            finally:
                self.db.rollback()

        app.dependency_overrides[get_db] = override_db
        self.addCleanup(app.dependency_overrides.clear)
        self.client = TestClient(app)

        # Create test gym
        uid = uuid4().hex[:6]
        self.gym = Gym(
            name=f"Aurum Report Club {uid}",
            address="100 Luxury Boulevard, Delhi",
            phone="9876543210",
            email=f"report_{uid}@aurum.com",
        )
        self.db.add(self.gym)
        self.db.flush()

        # Create Owner User
        self.owner = User(
            email=f"owner_{uid}@aurum.com",
            full_name="Rajesh Executive",
            hashed_password="hashed_test_password",
            is_email_verified=True,
            is_active=True,
        )
        self.db.add(self.owner)
        self.db.flush()

        self.owner_gu = GymUser(
            gym_id=self.gym.id,
            user_id=self.owner.id,
            role=GymRole.OWNER,
            is_active=True,
        )
        self.db.add(self.owner_gu)

        # Create Member User
        self.member_user = User(
            email=f"member_{uid}@aurum.com",
            full_name="Aman Client",
            hashed_password="hashed_test_password",
            is_email_verified=True,
            is_active=True,
        )
        self.db.add(self.member_user)
        self.db.flush()

        self.member_gu = GymUser(
            gym_id=self.gym.id,
            user_id=self.member_user.id,
            role=GymRole.MEMBER,
            is_active=True,
        )
        self.db.add(self.member_gu)

        # Create Membership Plan
        self.plan = MembershipPlan(
            gym_id=self.gym.id,
            name="Platinum Annual",
            duration_value=12,
            duration_unit=DurationUnit.MONTHS,
            price=Decimal("36000.00"),
            is_active=True,
        )
        self.db.add(self.plan)
        self.db.flush()

        # Create Member 1
        self.m1 = Member(
            gym_id=self.gym.id,
            user_id=self.member_user.id,
            member_code=f"MEM-REP1-{uid}",
            full_name="Aman Client",
            phone="+919811122233",
            email=self.member_user.email,
            joining_date=date.today() - timedelta(days=15),
        )
        self.db.add(self.m1)
        self.db.flush()

        # Membership for Member 1
        self.mem1 = MemberMembership(
            gym_id=self.gym.id,
            member_id=self.m1.id,
            plan_id=self.plan.id,
            plan_name_snapshot=self.plan.name,
            agreed_price=Decimal("36000.00"),
            start_date=date.today() - timedelta(days=15),
            end_date=date.today() + timedelta(days=5),  # Expiring in 5 days!
            status=MembershipStatus.ACTIVE,
        )
        self.db.add(self.mem1)
        self.db.flush()

        # Payment for Member 1 (Partial payment with balance due)
        self.pay1 = Payment(
            gym_id=self.gym.id,
            member_id=self.m1.id,
            membership_id=self.mem1.id,
            receipt_number=f"REC-REP1-{uid}",
            amount_paid=Decimal("20000.00"),
            total_amount=Decimal("36000.00"),
            balance_due=Decimal("16000.00"),
            payment_method=PaymentMethod.UPI,
            payment_status=PaymentStatus.PARTIAL,
            payment_date=date.today() - timedelta(days=10),
            collected_by_user_id=self.owner.id,
        )
        self.db.add(self.pay1)

        # Payment 2: Cash payment
        self.pay2 = Payment(
            gym_id=self.gym.id,
            member_id=self.m1.id,
            membership_id=self.mem1.id,
            receipt_number=f"REC-REP2-{uid}",
            amount_paid=Decimal("6000.00"),
            total_amount=Decimal("16000.00"),
            balance_due=Decimal("10000.00"),
            payment_method=PaymentMethod.CASH,
            payment_status=PaymentStatus.PARTIAL,
            payment_date=date.today() - timedelta(days=2),
            collected_by_user_id=self.owner.id,
        )
        self.db.add(self.pay2)

        # Attendance Record for Member 1
        checkin_dt = datetime.combine(date.today() - timedelta(days=1), datetime.min.time()).replace(hour=7, minute=30)
        checkout_dt = checkin_dt + timedelta(minutes=75)
        self.att1 = MemberAttendance(
            gym_id=self.gym.id,
            member_id=self.m1.id,
            attendance_date=date.today() - timedelta(days=1),
            check_in_time=checkin_dt,
            check_out_time=checkout_dt,
            duration_minutes=75,
            status=AttendanceStatus.COMPLETED,
            punch_source=PunchSource.DESK_MANUAL,
        )
        self.db.add(self.att1)

        self.db.commit()

        # Create Owner Auth Token
        now = utcnow()
        self.session_owner = AuthSession(
            id=uuid4().hex,
            user_id=self.owner.id,
            expires_at=now + timedelta(days=7),
        )
        self.session_member = AuthSession(
            id=uuid4().hex,
            user_id=self.member_user.id,
            expires_at=now + timedelta(days=7),
        )
        self.db.add_all([self.session_owner, self.session_member])
        self.db.commit()

        token = create_access_token(self.owner.id, self.session_owner.id)
        self.auth_headers = {"Authorization": f"Bearer {token}"}

        mem_token = create_access_token(self.member_user.id, self.session_member.id)
        self.member_auth_headers = {"Authorization": f"Bearer {mem_token}"}

    def test_financial_report(self):
        res = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/reports/financial",
            headers=self.auth_headers,
        )
        self.assertEqual(res.status_code, 200, res.text)
        data = res.json()
        self.assertIn("total_collected", data)
        self.assertEqual(float(data["total_collected"]), 26000.0)
        self.assertEqual(data["total_transactions"], 2)
        self.assertEqual(float(data["total_outstanding_dues"]), 10000.0)
        self.assertEqual(data["defaulters_count"], 1)

        # Check payment method breakdown
        methods = {m["method"]: m for m in data["by_payment_method"]}
        self.assertIn("upi", methods)
        self.assertIn("cash", methods)
        self.assertEqual(float(methods["upi"]["amount"]), 20000.0)
        self.assertEqual(float(methods["cash"]["amount"]), 6000.0)

    def test_memberships_report(self):
        res = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/reports/memberships",
            headers=self.auth_headers,
        )
        self.assertEqual(res.status_code, 200, res.text)
        data = res.json()
        self.assertEqual(data["total_members"], 1)
        self.assertEqual(data["active_members"], 1)
        self.assertEqual(data["new_registrations"], 1)
        self.assertEqual(data["expiring_in_7_days"], 1)
        self.assertEqual(len(data["expiring_members"]), 1)
        self.assertEqual(data["expiring_members"][0]["member_name"], "Aman Client")

        # Plan distribution
        self.assertEqual(len(data["plan_distribution"]), 1)
        self.assertEqual(data["plan_distribution"][0]["plan_name"], "Platinum Annual")

    def test_attendance_report(self):
        res = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/reports/attendance",
            headers=self.auth_headers,
        )
        self.assertEqual(res.status_code, 200, res.text)
        data = res.json()
        self.assertEqual(data["total_checkins"], 1)
        self.assertEqual(data["unique_members_attended"], 1)
        self.assertEqual(data["average_duration_minutes"], 75.0)
        self.assertIn("07:00 AM", data["busiest_hour"])

    def test_dues_report(self):
        res = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/reports/dues",
            headers=self.auth_headers,
        )
        self.assertEqual(res.status_code, 200, res.text)
        data = res.json()
        self.assertEqual(float(data["total_dues_amount"]), 10000.0)
        self.assertEqual(data["defaulters_count"], 1)
        self.assertEqual(len(data["items"]), 1)
        self.assertEqual(data["items"][0]["member_name"], "Aman Client")
        self.assertEqual(float(data["items"][0]["balance_due"]), 10000.0)

    def test_csv_exports(self):
        for rtype in ["financial", "dues", "attendance", "memberships"]:
            res = self.client.get(
                f"/api/v1/gyms/{self.gym.id}/reports/export/csv?report_type={rtype}",
                headers=self.auth_headers,
            )
            self.assertEqual(res.status_code, 200, f"Export failed for {rtype}: {res.text}")
            self.assertIn("text/csv", res.headers["content-type"])
            self.assertIn("attachment", res.headers["content-disposition"])
            self.assertTrue(len(res.content) > 0)
            # Verify UTF-8 BOM
            self.assertTrue(res.content.startswith(b"\xef\xbb\xbf"))

    def test_member_forbidden_access(self):
        # A normal gym member should NOT be allowed to access financial or gym reports
        res = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/reports/financial",
            headers=self.member_auth_headers,
        )
        self.assertEqual(res.status_code, 403)
