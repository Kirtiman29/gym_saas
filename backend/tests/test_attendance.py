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
    AttendanceStatus, AuthSession, DurationUnit, Gym, GymRole, GymUser, Member,
    MemberAttendance, MemberMembership, MembershipPlan, MembershipStatus,
    PunchSource, User,
)
from app.schemas.attendance import AttendancePunchIn, AttendancePunchOut, AttendanceQuickToggle


class AttendanceSchemaTests(unittest.TestCase):
    def test_punch_in_defaults(self):
        p = AttendancePunchIn(member_id=10)
        self.assertEqual(p.punch_source, PunchSource.DESK_MANUAL)
        self.assertIsNone(p.notes)

    def test_quick_toggle_schema(self):
        q = AttendanceQuickToggle(member_code="MEM-0001", punch_source=PunchSource.MEMBER_APP_QR)
        self.assertEqual(q.member_code, "MEM-0001")
        self.assertEqual(q.punch_source, PunchSource.MEMBER_APP_QR)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class AttendanceAPITests(unittest.TestCase):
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

        owner = User(full_name="Attendance Owner", email=f"owner-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        staff = User(full_name="Attendance Staff", email=f"staff-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        trainer = User(full_name="Attendance Trainer", email=f"trainer-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        gyms = [Gym(name="Gym Alpha", phone="9876500011", email="alpha@gym.com"), Gym(name="Gym Beta")]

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

        # Create members in Gym Alpha
        self.member1 = Member(
            gym_id=self.gid,
            member_code="MEM-101",
            full_name="Sunil Gavaskar",
            phone="9876510001",
            status="active",
        )
        self.member2 = Member(
            gym_id=self.gid,
            member_code="MEM-102",
            full_name="Kapil Dev",
            phone="9876510002",
            status="active",
        )
        self.blocked_member = Member(
            gym_id=self.gid,
            member_code="MEM-BLK",
            full_name="Blocked Guy",
            phone="9876510999",
            status="blocked",
        )
        self.db.add_all([self.member1, self.member2, self.blocked_member])
        self.db.flush()

        # Add active plan & membership for member1
        self.plan = MembershipPlan(
            gym_id=self.gid,
            name="Gold Annual Pass",
            price=Decimal("12000.00"),
            duration_value=12,
            duration_unit=DurationUnit.MONTHS,
            is_active=True,
        )
        self.db.add(self.plan)
        self.db.flush()

        self.m1_membership = MemberMembership(
            gym_id=self.gid,
            member_id=self.member1.id,
            plan_id=self.plan.id,
            plan_name_snapshot="Gold Annual Pass",
            agreed_price=Decimal("12000.00"),
            start_date=date.today() - timedelta(days=30),
            end_date=date.today() + timedelta(days=335),
            status=MembershipStatus.ACTIVE,
        )
        self.db.add(self.m1_membership)
        self.member1.assigned_trainer_id = trainer.id
        self.member2.assigned_trainer_id = trainer.id
        self.db.add(MemberMembership(
            gym_id=self.gid, member_id=self.member2.id, plan_id=self.plan.id,
            plan_name_snapshot=self.plan.name, agreed_price=Decimal('12000'),
            start_date=date.today() - timedelta(days=30), end_date=date.today() + timedelta(days=335),
            status=MembershipStatus.ACTIVE,
        ))

        owner_session = uuid4().hex
        staff_session = uuid4().hex
        trainer_session = uuid4().hex
        self.db.add_all([
            AuthSession(id=owner_session, user_id=self.owner_id, expires_at=utcnow() + timedelta(days=1)),
            AuthSession(id=staff_session, user_id=self.staff_id, expires_at=utcnow() + timedelta(days=1)),
            AuthSession(id=trainer_session, user_id=self.trainer_id, expires_at=utcnow() + timedelta(days=1)),
        ])
        self.db.commit()

        self.tokens = {
            self.owner_id: create_access_token(self.owner_id, owner_session),
            self.staff_id: create_access_token(self.staff_id, staff_session),
            self.trainer_id: create_access_token(self.trainer_id, trainer_session),
        }

        self.client = TestClient(app)

    def auth_headers(self, user_id: int):
        token = self.tokens[user_id]
        return {"Authorization": f"Bearer {token}"}

    def test_punch_in_active_member(self):
        res = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member1.id, "punch_source": "desk_manual"},
        )
        self.assertEqual(res.status_code, 200, res.text)
        data = res.json()
        self.assertEqual(data["member_code"], "MEM-101")
        self.assertEqual(data["status"], "inside")
        self.assertEqual(data["plan_name"], "Gold Annual Pass")
        self.assertEqual(data["membership_status"], "active")
        self.assertIsNone(data["check_out_time"])

    def test_double_punch_in_prevented(self):
        # First punch in
        res1 = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member1.id},
        )
        self.assertEqual(res1.status_code, 200)

        # Second punch in should fail with 400
        res2 = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member1.id},
        )
        self.assertEqual(res2.status_code, 400)
        self.assertIn("already checked in", res2.json()["detail"])

    def test_punch_out_calculates_duration(self):
        punch_in_res = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.staff_id),
            json={"member_code": "MEM-101"},
        )
        att_id = punch_in_res.json()["id"]

        # Punch out
        res = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/{att_id}/punch-out",
            headers=self.auth_headers(self.staff_id),
            json={"notes": "Leg day completed"},
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertEqual(data["status"], "completed")
        self.assertIsNotNone(data["check_out_time"])
        self.assertGreaterEqual(data["duration_minutes"], 1)
        self.assertIn("Leg day completed", data["notes"])

    def test_quick_toggle_flow(self):
        # 1. Toggle when outside -> punches IN
        res1 = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/quick-toggle",
            headers=self.auth_headers(self.staff_id),
            json={"member_code": "MEM-102"},
        )
        self.assertEqual(res1.status_code, 200)
        self.assertEqual(res1.json()["status"], "inside")

        # 2. Toggle when inside -> punches OUT
        res2 = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/quick-toggle",
            headers=self.auth_headers(self.staff_id),
            json={"member_code": "MEM-102"},
        )
        self.assertEqual(res2.status_code, 200)
        self.assertEqual(res2.json()["status"], "completed")

    def test_live_floor_roster_and_crowd(self):
        # Punch in member1 and member2
        self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member1.id},
        )
        self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member2.id},
        )

        res = self.client.get(
            f"/api/v1/gyms/{self.gid}/attendance/live",
            headers=self.auth_headers(self.trainer_id),
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertEqual(data["currently_inside_count"], 2)
        self.assertEqual(data["crowd_level"], "low")
        self.assertEqual(len(data["items"]), 2)
        self.assertEqual(data["items"][0]["member_code"], "MEM-102")

    def test_blocked_member_denied(self):
        res = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.blocked_member.id},
        )
        self.assertEqual(res.status_code, 400)
        self.assertIn("blocked", res.json()["detail"].lower())

    def test_auto_checkout_stale_sessions(self):
        # Create an attendance from 5 hours ago
        stale_record = MemberAttendance(
            gym_id=self.gid,
            member_id=self.member1.id,
            check_in_time=utcnow() - timedelta(hours=5),
            attendance_date=date.today(),
            status=AttendanceStatus.INSIDE,
            punch_source=PunchSource.DESK_MANUAL,
        )
        self.db.add(stale_record)
        self.db.commit()

        # Call live floor endpoint which triggers auto-checkout sweep
        res = self.client.get(
            f"/api/v1/gyms/{self.gid}/attendance/live",
            headers=self.auth_headers(self.owner_id),
        )
        self.assertEqual(res.status_code, 200)

        # Verify stale session was auto checked out
        self.db.refresh(stale_record)
        self.assertEqual(stale_record.status, AttendanceStatus.AUTO_CHECKED_OUT)
        self.assertEqual(stale_record.duration_minutes, 240)

    def test_attendance_analytics_and_stats(self):
        # Punch in and punch out
        p_res = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member1.id},
        )
        att_id = p_res.json()["id"]

        analytics_res = self.client.get(
            f"/api/v1/gyms/{self.gid}/attendance/analytics",
            headers=self.auth_headers(self.owner_id),
        )
        self.assertEqual(analytics_res.status_code, 200)
        a_data = analytics_res.json()
        self.assertGreaterEqual(a_data["today_checkins"], 1)
        self.assertGreaterEqual(a_data["currently_on_floor"], 1)

        # Member stats
        stats_res = self.client.get(
            f"/api/v1/gyms/{self.gid}/attendance/members/{self.member1.id}/stats",
            headers=self.auth_headers(self.owner_id),
        )
        self.assertEqual(stats_res.status_code, 200)
        s_data = stats_res.json()
        self.assertGreaterEqual(s_data["total_visits_lifetime"], 1)
        self.assertEqual(s_data["current_streak_days"], 1)

    def test_digital_member_pass(self):
        res = self.client.get(
            f"/api/v1/gyms/{self.gid}/attendance/members/{self.member1.id}/digital-pass",
            headers=self.auth_headers(self.owner_id),
        )
        self.assertEqual(res.status_code, 200)
        pass_data = res.json()
        self.assertEqual(pass_data["member_code"], "MEM-101")
        self.assertEqual(pass_data["full_name"], "Sunil Gavaskar")
        self.assertEqual(pass_data["plan_name"], "Gold Annual Pass")
        self.assertIn("AURUM:", pass_data["qr_data"])

    def test_gym_isolation(self):
        # Punch in in gym Alpha
        res = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.owner_id),
            json={"member_id": self.member1.id},
        )
        att_id = res.json()["id"]

        # Try to punch out in gym Beta (other gym)
        res_other = self.client.post(
            f"/api/v1/gyms/{self.other_gid}/attendance/{att_id}/punch-out",
            headers=self.auth_headers(self.owner_id),
            json={},
        )
        self.assertEqual(res_other.status_code, 404)

    def test_trainer_has_read_only_access(self):
        # Trainer can view live roster
        res_live = self.client.get(
            f"/api/v1/gyms/{self.gid}/attendance/live",
            headers=self.auth_headers(self.trainer_id),
        )
        self.assertEqual(res_live.status_code, 200)

        # Trainer cannot punch in (requires staff or owner)
        res_punch = self.client.post(
            f"/api/v1/gyms/{self.gid}/attendance/punch-in",
            headers=self.auth_headers(self.trainer_id),
            json={"member_id": self.member1.id},
        )
        self.assertEqual(res_punch.status_code, 403)
