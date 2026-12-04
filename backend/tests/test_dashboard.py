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
    MemberStatus,
    MembershipPlan,
    MembershipStatus,
    Payment,
    PaymentMethod,
    PaymentStatus,
    PunchSource,
    User,
)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class DashboardAPITests(unittest.TestCase):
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

        owner = User(
            full_name="Dashboard Owner",
            email=f"dash-owner-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        trainer = User(
            full_name="Dashboard Trainer",
            email=f"dash-trainer-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        stranger = User(
            full_name="Stranger User",
            email=f"dash-stranger-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )

        gym1 = Gym(name="Elite Aurum Fitness")
        gym2 = Gym(name="Other Club Beta")
        self.db.add_all([owner, trainer, stranger, gym1, gym2])
        self.db.flush()

        self.db.add_all(
            [
                GymUser(user_id=owner.id, gym_id=gym1.id, role=GymRole.OWNER),
                GymUser(user_id=trainer.id, gym_id=gym1.id, role=GymRole.TRAINER),
                GymUser(user_id=owner.id, gym_id=gym2.id, role=GymRole.OWNER),
            ]
        )
        self.db.flush()

        # Create sessions
        now = utcnow()
        s_owner_id = uuid4().hex
        s_trainer_id = uuid4().hex
        s_stranger_id = uuid4().hex

        s_owner = AuthSession(
            id=s_owner_id,
            user_id=owner.id,
            expires_at=now + timedelta(days=1),
        )
        s_trainer = AuthSession(
            id=s_trainer_id,
            user_id=trainer.id,
            expires_at=now + timedelta(days=1),
        )
        s_stranger = AuthSession(
            id=s_stranger_id,
            user_id=stranger.id,
            expires_at=now + timedelta(days=1),
        )
        self.db.add_all([s_owner, s_trainer, s_stranger])
        self.db.flush()

        self.owner_token = create_access_token(owner.id, s_owner_id)
        self.trainer_token = create_access_token(trainer.id, s_trainer_id)
        self.stranger_token = create_access_token(stranger.id, s_stranger_id)

        self.gym1 = gym1
        self.gym2 = gym2

        # Members in Gym 1
        m1 = Member(
            gym_id=gym1.id,
            member_code="MEM-001",
            full_name="Pooja Sharma",
            phone="9876543210",
            status=MemberStatus.ACTIVE,
            joining_date=date.today(),
        )
        m2 = Member(
            gym_id=gym1.id,
            member_code="MEM-002",
            full_name="Aman Verma",
            phone="9812345678",
            status=MemberStatus.ACTIVE,
            joining_date=date.today(),
        )
        m3 = Member(
            gym_id=gym1.id,
            member_code="MEM-003",
            full_name="Rohan Mehta",
            phone="9833344455",
            status=MemberStatus.ACTIVE,
            joining_date=date.today() - timedelta(days=30),
        )
        self.db.add_all([m1, m2, m3])
        self.db.flush()
        self.m1 = m1
        self.m2 = m2
        self.m3 = m3

        # Plan & Memberships in Gym 1
        plan = MembershipPlan(
            gym_id=gym1.id,
            name="Quarterly Gold",
            price=Decimal("6000.00"),
            duration_value=3,
            duration_unit=DurationUnit.MONTHS,
        )
        self.db.add(plan)
        self.db.flush()

        # m1: Expiring in 3 days, full payment done
        today = date.today()
        mem1 = MemberMembership(
            gym_id=gym1.id,
            member_id=m1.id,
            plan_id=plan.id,
            plan_name_snapshot="Quarterly Gold",
            agreed_price=Decimal("6000.00"),
            start_date=today - timedelta(days=87),
            end_date=today + timedelta(days=3),
            status=MembershipStatus.ACTIVE,
        )
        # m2: Due balance (6000 agreed, 3500 paid -> 2500 due)
        mem2 = MemberMembership(
            gym_id=gym1.id,
            member_id=m2.id,
            plan_id=plan.id,
            plan_name_snapshot="Quarterly Gold",
            agreed_price=Decimal("6000.00"),
            start_date=today,
            end_date=today + timedelta(days=90),
            status=MembershipStatus.ACTIVE,
        )
        self.db.add_all([mem1, mem2])
        self.db.flush()

        # Payments in Gym 1
        p1 = Payment(
            gym_id=gym1.id,
            member_id=m1.id,
            membership_id=mem1.id,
            receipt_number="REC-001",
            amount_paid=Decimal("6000.00"),
            total_amount=Decimal("6000.00"),
            balance_due=Decimal("0.00"),
            payment_method=PaymentMethod.UPI,
            payment_status=PaymentStatus.PAID,
            payment_date=today,
            collected_by_user_id=owner.id,
        )
        p2 = Payment(
            gym_id=gym1.id,
            member_id=m2.id,
            membership_id=mem2.id,
            receipt_number="REC-002",
            amount_paid=Decimal("3500.00"),
            total_amount=Decimal("6000.00"),
            balance_due=Decimal("2500.00"),
            payment_method=PaymentMethod.CASH,
            payment_status=PaymentStatus.PARTIAL,
            payment_date=today,
            collected_by_user_id=owner.id,
        )
        self.db.add_all([p1, p2])
        self.db.flush()

        # Attendance in Gym 1
        # m1: currently inside
        att1 = MemberAttendance(
            gym_id=gym1.id,
            member_id=m1.id,
            check_in_time=utcnow() - timedelta(minutes=30),
            attendance_date=today,
            punch_source=PunchSource.DESK_MANUAL,
            status=AttendanceStatus.INSIDE,
            recorded_by_user_id=owner.id,
        )
        # m3: last visit 12 days ago (absentee)
        past_12 = today - timedelta(days=12)
        att3 = MemberAttendance(
            gym_id=gym1.id,
            member_id=m3.id,
            check_in_time=datetime(past_12.year, past_12.month, past_12.day, 10, 0),
            check_out_time=datetime(past_12.year, past_12.month, past_12.day, 11, 0),
            attendance_date=past_12,
            duration_minutes=60,
            punch_source=PunchSource.MEMBER_APP_QR,
            status=AttendanceStatus.COMPLETED,
            recorded_by_user_id=owner.id,
        )
        self.db.add_all([att1, att3])
        self.db.commit()

        self.client = TestClient(app)

    def test_get_dashboard_overview_owner(self):
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym1.id}/dashboard/overview",
            headers={"Authorization": f"Bearer {self.owner_token}"},
        )
        self.assertEqual(resp.status_code, 200)
        data = resp.json()

        self.assertEqual(data["gym_id"], self.gym1.id)
        self.assertEqual(data["gym_name"], "Elite Aurum Fitness")

        # KPIs
        kpis = data["kpis"]
        self.assertEqual(kpis["today_checkins"], 1)
        self.assertEqual(kpis["currently_on_floor"], 1)
        self.assertEqual(kpis["crowd_level"], "low")
        self.assertEqual(Decimal(str(kpis["today_collection"])), Decimal("9500.00"))
        self.assertEqual(Decimal(str(kpis["this_month_collection"])), Decimal("9500.00"))
        self.assertEqual(kpis["total_members"], 3)
        self.assertEqual(kpis["total_active_members"], 3)
        self.assertEqual(kpis["expiring_soon_count"], 1)
        self.assertEqual(Decimal(str(kpis["total_dues_amount"])), Decimal("2500.00"))
        self.assertGreaterEqual(kpis["absentee_count"], 1)

        # Live floor items
        live_floor = data["live_floor"]
        self.assertEqual(len(live_floor), 1)
        self.assertEqual(live_floor[0]["member_name"], "Pooja Sharma")
        self.assertEqual(live_floor[0]["member_code"], "MEM-001")
        self.assertGreaterEqual(live_floor[0]["minutes_inside"], 25)

        # Expiring soon
        expiring = data["expiring_soon"]
        self.assertEqual(len(expiring), 1)
        self.assertEqual(expiring[0]["member_name"], "Pooja Sharma")
        self.assertEqual(expiring[0]["days_remaining"], 3)

        # Pending dues
        dues = data["pending_dues"]
        self.assertEqual(len(dues), 1)
        self.assertEqual(dues[0]["member_name"], "Aman Verma")
        self.assertEqual(Decimal(str(dues[0]["balance_due"])), Decimal("2500.00"))

        # Absentees
        absentees = data["absentees"]
        self.assertTrue(any(a["member_name"] == "Rohan Mehta" for a in absentees))

        # Recent activity stream
        activity = data["recent_activity"]
        self.assertGreater(len(activity), 0)
        types = [act["activity_type"] for act in activity]
        self.assertIn("payment", types)
        self.assertIn("check_in", types)
        self.assertIn("member_joined", types)

    def test_dashboard_overview_trainer_denied(self):
        # Executive totals are for owners/staff; trainers use assigned member views.
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym1.id}/dashboard/overview",
            headers={"Authorization": f"Bearer {self.trainer_token}"},
        )
        self.assertEqual(resp.status_code, 403)

    def test_dashboard_overview_tenant_isolation(self):
        # Gym 2 has 0 members and 0 attendance
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym2.id}/dashboard/overview",
            headers={"Authorization": f"Bearer {self.owner_token}"},
        )
        self.assertEqual(resp.status_code, 200)
        data = resp.json()
        self.assertEqual(data["gym_id"], self.gym2.id)
        self.assertEqual(data["kpis"]["today_checkins"], 0)
        self.assertEqual(data["kpis"]["currently_on_floor"], 0)
        self.assertEqual(Decimal(str(data["kpis"]["today_collection"])), Decimal("0.00"))
        self.assertEqual(len(data["live_floor"]), 0)
        self.assertEqual(len(data["expiring_soon"]), 0)

    def test_dashboard_unauthorized_denied(self):
        # Stranger not part of gym1 gets 404 Not Found (multi-tenant security)
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym1.id}/dashboard/overview",
            headers={"Authorization": f"Bearer {self.stranger_token}"},
        )
        self.assertEqual(resp.status_code, 404)
