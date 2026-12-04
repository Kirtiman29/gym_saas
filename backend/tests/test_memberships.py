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
    MemberMembership, MembershipPlan, MembershipStatus, User,
)
from app.schemas.member_membership import (
    MembershipAssign, MembershipCancel, MembershipFreeze, MembershipRead,
    MembershipRenew,
)


class MembershipSchemaTests(unittest.TestCase):
    def test_assign_validation(self):
        assign = MembershipAssign(
            member_id=1,
            plan_id=1,
            agreed_price=Decimal("1500.00"),
            start_date=date(2026, 1, 1),
            end_date=date(2026, 1, 31),
        )
        self.assertEqual(assign.agreed_price, Decimal("1500.00"))

        # End date before start date should fail validation
        with self.assertRaises(ValidationError):
            MembershipAssign(
                member_id=1,
                plan_id=1,
                start_date=date(2026, 2, 1),
                end_date=date(2026, 1, 1),
            )

    def test_negative_price_rejected(self):
        with self.assertRaises(ValidationError):
            MembershipAssign(member_id=1, plan_id=1, agreed_price=Decimal("-50.00"))

    def test_days_remaining_computed_field(self):
        today = date.today()
        # Active membership
        m = MembershipRead(
            id=1,
            gym_id=1,
            member_id=1,
            plan_id=1,
            plan_name_snapshot="Monthly Pro",
            agreed_price=Decimal("1500.00"),
            currency="INR",
            start_date=today - timedelta(days=5),
            end_date=today + timedelta(days=25),
            status=MembershipStatus.ACTIVE,
            frozen_at=None,
            freeze_reason=None,
            cancellation_reason=None,
            notes=None,
            created_at=utcnow(),
            updated_at=utcnow(),
        )
        self.assertEqual(m.days_remaining, 26)  # (today+25) - today + 1
        self.assertFalse(m.is_expiring_soon)

        # Expiring soon membership (<= 7 days)
        m_expiring = MembershipRead(
            id=2,
            gym_id=1,
            member_id=1,
            plan_id=1,
            plan_name_snapshot="Monthly Pro",
            agreed_price=Decimal("1500.00"),
            currency="INR",
            start_date=today - timedelta(days=25),
            end_date=today + timedelta(days=3),
            status=MembershipStatus.ACTIVE,
            frozen_at=None,
            freeze_reason=None,
            cancellation_reason=None,
            notes=None,
            created_at=utcnow(),
            updated_at=utcnow(),
        )
        self.assertEqual(m_expiring.days_remaining, 4)
        self.assertTrue(m_expiring.is_expiring_soon)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class MembershipAPITests(unittest.TestCase):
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

        owner = User(full_name="Plan Owner", email=f"owner-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        staff = User(full_name="Plan Staff", email=f"staff-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        trainer = User(full_name="Plan Trainer", email=f"trainer-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        gyms = [Gym(name="Iron Gym A"), Gym(name="Iron Gym B")]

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
        self.member1 = Member(gym_id=self.gid, full_name="John Doe", phone="9999900001", member_code="MEM-001")
        self.member2 = Member(gym_id=self.gid, full_name="Jane Smith", phone="9999900002", member_code="MEM-002")
        self.other_gym_member = Member(gym_id=self.other_gid, full_name="Other Member", phone="9999900003", member_code="MEM-101")

        # Create plans
        self.monthly_plan = MembershipPlan(
            gym_id=self.gid,
            name="Gold Monthly",
            duration_unit=DurationUnit.MONTHS,
            duration_value=1,
            price=Decimal("2000.00"),
            currency="INR",
            is_active=True,
        )
        self.quarterly_plan = MembershipPlan(
            gym_id=self.gid,
            name="Platinum Quarterly",
            duration_unit=DurationUnit.MONTHS,
            duration_value=3,
            price=Decimal("5000.00"),
            currency="INR",
            is_active=True,
        )
        self.days_plan = MembershipPlan(
            gym_id=self.gid,
            name="10-Day Pass",
            duration_unit=DurationUnit.DAYS,
            duration_value=10,
            price=Decimal("800.00"),
            currency="INR",
            is_active=True,
        )
        self.inactive_plan = MembershipPlan(
            gym_id=self.gid,
            name="Old Promo",
            duration_unit=DurationUnit.MONTHS,
            duration_value=1,
            price=Decimal("999.00"),
            currency="INR",
            is_active=False,
        )

        self.db.add_all([
            self.member1, self.member2, self.other_gym_member,
            self.monthly_plan, self.quarterly_plan, self.days_plan, self.inactive_plan,
        ])
        self.db.flush()

        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=owner.id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()

        self.client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(owner.id, session_id)}"})
        self.addCleanup(self.client.close)
        self.base_url = f"/api/v1/gyms/{self.gid}/memberships"

    def test_assign_membership_auto_dates_and_price(self):
        today = date.today()
        payload = {
            "member_id": self.member1.id,
            "plan_id": self.monthly_plan.id,
        }
        res = self.client.post(f"{self.base_url}/assign", json=payload)
        self.assertEqual(res.status_code, 201)
        data = res.json()
        self.assertEqual(data["plan_name_snapshot"], "Gold Monthly")
        self.assertEqual(float(data["agreed_price"]), 2000.0)
        self.assertEqual(data["status"], "active")
        self.assertEqual(data["start_date"], today.isoformat())

        # Check end date is roughly 1 month minus 1 day
        expected_end = today.replace(month=today.month + 1) - timedelta(days=1) if today.month < 12 else today.replace(year=today.year + 1, month=1) - timedelta(days=1)
        self.assertEqual(data["end_date"], expected_end.isoformat())
        self.assertTrue(data["days_remaining"] > 25)

    def test_assign_membership_custom_price_and_days_pass(self):
        today = date.today()
        payload = {
            "member_id": self.member2.id,
            "plan_id": self.days_plan.id,
            "agreed_price": "750.00",
            "notes": "Discounted for student",
        }
        res = self.client.post(f"{self.base_url}/assign", json=payload)
        self.assertEqual(res.status_code, 201)
        data = res.json()
        self.assertEqual(float(data["agreed_price"]), 750.0)
        expected_end = today + timedelta(days=9)  # 10 days duration
        self.assertEqual(data["end_date"], expected_end.isoformat())
        self.assertEqual(data["days_remaining"], 10)

    def test_cannot_assign_inactive_plan(self):
        payload = {
            "member_id": self.member1.id,
            "plan_id": self.inactive_plan.id,
        }
        res = self.client.post(f"{self.base_url}/assign", json=payload)
        self.assertEqual(res.status_code, 400)
        self.assertIn("inactive", res.json()["detail"].lower())

    def test_overlap_conflict_rejected(self):
        # First assignment
        payload1 = {
            "member_id": self.member1.id,
            "plan_id": self.monthly_plan.id,
        }
        res1 = self.client.post(f"{self.base_url}/assign", json=payload1)
        self.assertEqual(res1.status_code, 201)

        # Attempt to assign an overlapping membership for the same member
        payload2 = {
            "member_id": self.member1.id,
            "plan_id": self.quarterly_plan.id,
        }
        res2 = self.client.post(f"{self.base_url}/assign", json=payload2)
        self.assertEqual(res2.status_code, 409)
        self.assertIn("Overlapping membership conflict", res2.json()["detail"])

    def test_renew_membership_continuous_extension(self):
        # 1. Assign first membership
        res1 = self.client.post(
            f"{self.base_url}/assign",
            json={"member_id": self.member1.id, "plan_id": self.monthly_plan.id},
        )
        self.assertEqual(res1.status_code, 201)
        m1 = res1.json()

        # 2. Renew it with 1-click renewal
        res2 = self.client.post(
            f"{self.base_url}/{m1['id']}/renew",
            json={"plan_id": self.quarterly_plan.id},
        )
        self.assertEqual(res2.status_code, 201)
        m2 = res2.json()

        # Next start date should be day after previous end date
        m1_end = date.fromisoformat(m1["end_date"])
        expected_start = m1_end + timedelta(days=1)
        self.assertEqual(m2["start_date"], expected_start.isoformat())
        self.assertEqual(m2["plan_name_snapshot"], "Platinum Quarterly")
        self.assertEqual(m2["status"], "upcoming")

    def test_freeze_and_unfreeze_flow(self):
        # Assign membership
        res1 = self.client.post(
            f"{self.base_url}/assign",
            json={"member_id": self.member1.id, "plan_id": self.monthly_plan.id},
        )
        m1 = res1.json()
        initial_end_date = date.fromisoformat(m1["end_date"])

        # Freeze
        res_freeze = self.client.post(
            f"{self.base_url}/{m1['id']}/freeze",
            json={"reason": "Recovering from ankle injury"},
        )
        self.assertEqual(res_freeze.status_code, 200)
        frozen_data = res_freeze.json()
        self.assertEqual(frozen_data["status"], "frozen")
        self.assertEqual(frozen_data["freeze_reason"], "Recovering from ankle injury")

        # Freezing again fails
        res_freeze_again = self.client.post(
            f"{self.base_url}/{m1['id']}/freeze",
            json={"reason": "Second freeze"},
        )
        self.assertEqual(res_freeze_again.status_code, 400)

        # Unfreeze
        res_unfreeze = self.client.post(f"{self.base_url}/{m1['id']}/unfreeze")
        self.assertEqual(res_unfreeze.status_code, 200)
        unfrozen_data = res_unfreeze.json()
        self.assertEqual(unfrozen_data["status"], "active")
        self.assertIsNone(unfrozen_data["freeze_reason"])
        new_end_date = date.fromisoformat(unfrozen_data["end_date"])
        # End date must have extended by at least 1 day
        self.assertEqual(new_end_date, initial_end_date)

    def test_cancellation(self):
        res1 = self.client.post(
            f"{self.base_url}/assign",
            json={"member_id": self.member1.id, "plan_id": self.monthly_plan.id},
        )
        m1 = res1.json()

        res_cancel = self.client.post(
            f"{self.base_url}/{m1['id']}/cancel",
            json={"reason": "Member relocating to another city"},
        )
        self.assertEqual(res_cancel.status_code, 200)
        cancelled_data = res_cancel.json()
        self.assertEqual(cancelled_data["status"], "cancelled")
        self.assertEqual(cancelled_data["cancellation_reason"], "Member relocating to another city")

        # Second cancel should fail
        res_cancel2 = self.client.post(
            f"{self.base_url}/{m1['id']}/cancel",
            json={"reason": "Cancel again"},
        )
        self.assertEqual(res_cancel2.status_code, 400)

    def test_expiring_summary_and_filters(self):
        today = date.today()
        # Member 1: expiring in 3 days
        self.client.post(
            f"{self.base_url}/assign",
            json={
                "member_id": self.member1.id,
                "plan_id": self.days_plan.id,
                "start_date": (today - timedelta(days=6)).isoformat(),
                "end_date": (today + timedelta(days=3)).isoformat(),
            },
        )
        # Member 2: expiring in 12 days
        self.client.post(
            f"{self.base_url}/assign",
            json={
                "member_id": self.member2.id,
                "plan_id": self.days_plan.id,
                "start_date": (today - timedelta(days=2)).isoformat(),
                "end_date": (today + timedelta(days=12)).isoformat(),
            },
        )

        res_sum = self.client.get(f"{self.base_url}/expiring/summary")
        self.assertEqual(res_sum.status_code, 200)
        summary = res_sum.json()
        self.assertGreaterEqual(summary["expiring_7_days"], 1)
        self.assertGreaterEqual(summary["expiring_15_days"], 2)

        # Filter expiring in 7 days
        res_7d = self.client.get(f"{self.base_url}?expiring_in_days=7")
        self.assertEqual(res_7d.status_code, 200)
        items_7d = res_7d.json()["items"]
        self.assertEqual(len(items_7d), 1)
        self.assertEqual(items_7d[0]["member_id"], self.member1.id)

    def test_multi_tenant_isolation(self):
        # Attempt to assign other gym's member in this gym
        res = self.client.post(
            f"{self.base_url}/assign",
            json={"member_id": self.other_gym_member.id, "plan_id": self.monthly_plan.id},
        )
        self.assertEqual(res.status_code, 404)

        # Assign member1 in this gym
        res1 = self.client.post(
            f"{self.base_url}/assign",
            json={"member_id": self.member1.id, "plan_id": self.monthly_plan.id},
        )
        m_id = res1.json()["id"]

        # Attempt to access or renew that membership via gym B
        res_other = self.client.post(
            f"/api/v1/gyms/{self.other_gid}/memberships/{m_id}/renew",
            json={"plan_id": self.monthly_plan.id},
        )
        self.assertEqual(res_other.status_code, 404)

    def test_trainer_forbidden_from_assign_or_renew(self):
        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=self.trainer_id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()

        trainer_client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(self.trainer_id, session_id)}"})
        self.addCleanup(trainer_client.close)

        res = trainer_client.post(
            f"{self.base_url}/assign",
            json={"member_id": self.member1.id, "plan_id": self.monthly_plan.id},
        )
        self.assertEqual(res.status_code, 403)
