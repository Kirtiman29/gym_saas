import os
import unittest
from datetime import date, timedelta
from decimal import Decimal
from uuid import uuid4
from unittest.mock import patch

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.db.session import get_db
from app.main import app
from app.models import (
    AuthSession,
    DurationUnit,
    Gym,
    GymRole,
    GymUser,
    Member,
    MemberMembership,
    MemberStatus,
    MembershipPlan,
    MembershipStatus,
    User,
)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class StaffAPITests(unittest.TestCase):
    def setUp(self):
        delivery = patch('app.services.mail.deliver_pending', return_value=0)
        delivery.start()
        self.addCleanup(delivery.stop)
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

        # Setup users
        self.owner = User(
            full_name="Gym Owner Boss",
            email=f"owner-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        self.trainer = User(
            full_name="Senior Trainer Vikram",
            email=f"vikram-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        self.staff_user = User(
            full_name="Front Desk Priya",
            email=f"priya-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        self.member_user = User(
            full_name="Gym Member Rahul",
            email=f"rahul-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        self.stranger = User(
            full_name="Stranger User",
            email=f"stranger-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )

        self.gym = Gym(name="Aurum Staff Test Club")
        self.db.add_all([self.owner, self.trainer, self.staff_user, self.member_user, self.stranger, self.gym])
        self.db.flush()

        self.gu_owner = GymUser(user_id=self.owner.id, gym_id=self.gym.id, role=GymRole.OWNER)
        self.gu_trainer = GymUser(user_id=self.trainer.id, gym_id=self.gym.id, role=GymRole.TRAINER)
        self.gu_staff = GymUser(user_id=self.staff_user.id, gym_id=self.gym.id, role=GymRole.STAFF)
        self.gu_member = GymUser(user_id=self.member_user.id, gym_id=self.gym.id, role=GymRole.MEMBER)

        self.db.add_all([self.gu_owner, self.gu_trainer, self.gu_staff, self.gu_member])
        self.db.flush()

        # Auth sessions
        now = utcnow()
        s_owner = AuthSession(id=uuid4().hex, user_id=self.owner.id, expires_at=now + timedelta(days=1))
        s_trainer = AuthSession(id=uuid4().hex, user_id=self.trainer.id, expires_at=now + timedelta(days=1))
        s_staff = AuthSession(id=uuid4().hex, user_id=self.staff_user.id, expires_at=now + timedelta(days=1))
        s_member = AuthSession(id=uuid4().hex, user_id=self.member_user.id, expires_at=now + timedelta(days=1))
        s_stranger = AuthSession(id=uuid4().hex, user_id=self.stranger.id, expires_at=now + timedelta(days=1))

        self.db.add_all([s_owner, s_trainer, s_staff, s_member, s_stranger])
        self.db.flush()

        self.owner_token = create_access_token(self.owner.id, s_owner.id)
        self.trainer_token = create_access_token(self.trainer.id, s_trainer.id)
        self.staff_token = create_access_token(self.staff_user.id, s_staff.id)
        self.member_token = create_access_token(self.member_user.id, s_member.id)
        self.stranger_token = create_access_token(self.stranger.id, s_stranger.id)

        # Create members in this gym
        self.m1 = Member(
            gym_id=self.gym.id,
            member_code="TEST-001",
            full_name="Aman Verma",
            phone="+919876543210",
            status=MemberStatus.ACTIVE,
            assigned_trainer_id=self.trainer.id,
        )
        self.m2 = Member(
            gym_id=self.gym.id,
            member_code="TEST-002",
            full_name="Neha Gupta",
            phone="+919876543211",
            status=MemberStatus.ACTIVE,
            assigned_trainer_id=self.trainer.id,
        )
        self.m3 = Member(
            gym_id=self.gym.id,
            member_code="TEST-003",
            full_name="Rohit Sharma",
            phone="+919876543212",
            status=MemberStatus.ACTIVE,
            assigned_trainer_id=None,
        )
        self.db.add_all([self.m1, self.m2, self.m3])
        self.db.flush()

        # Create a membership plan and active membership for m1
        plan = MembershipPlan(
            gym_id=self.gym.id,
            name="Pro Annual Strength",
            price=Decimal("15000.00"),
            duration_value=12,
            duration_unit=DurationUnit.MONTHS,
        )
        self.db.add(plan)
        self.db.flush()

        mm1 = MemberMembership(
            gym_id=self.gym.id,
            member_id=self.m1.id,
            plan_id=plan.id,
            plan_name_snapshot=plan.name,
            agreed_price=Decimal("15000.00"),
            start_date=date.today(),
            end_date=date.today() + timedelta(days=365),
            status=MembershipStatus.ACTIVE,
        )
        self.db.add(mm1)
        self.db.commit()

        self.client = TestClient(app)

    def auth_headers(self, token: str) -> dict[str, str]:
        return {"Authorization": f"Bearer {token}"}

    def test_list_gym_staff_success(self):
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/staff",
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 200)
        data = resp.json()

        # Check summary KPIs
        self.assertEqual(data["summary"]["total_staff"], 3)  # Owner, Trainer, Staff
        self.assertEqual(data["summary"]["active_trainers"], 1)
        self.assertEqual(data["summary"]["active_front_desk"], 1)
        self.assertEqual(data["summary"]["total_assigned_trainees"], 2)

        # Check list items
        items = data["items"]
        self.assertEqual(len(items), 3)

        trainer_item = next(i for i in items if i["user_id"] == self.trainer.id)
        self.assertEqual(trainer_item["role"], "trainer")
        self.assertEqual(trainer_item["assigned_trainees_count"], 2)
        self.assertTrue(trainer_item["is_active"])

    def test_list_gym_staff_member_denied(self):
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/staff",
            headers=self.auth_headers(self.member_token),
        )
        self.assertEqual(resp.status_code, 403)

    def test_add_staff_new_user_success(self):
        payload = {
            "full_name": "Karan Mehra",
            "email": f"karan-{uuid4().hex}@example.com",
            "phone": "+919876543299",
            "role": "trainer",
            "password": "StrongPassword123!",
        }
        resp = self.client.post(
            f"/api/v1/gyms/{self.gym.id}/staff",
            json=payload,
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 201)
        data = resp.json()
        self.assertEqual(data["full_name"], "Karan Mehra")
        self.assertEqual(data["role"], "trainer")
        self.assertTrue(data["is_active"])
        self.assertEqual(data["assigned_trainees_count"], 0)

        # Verify in DB
        user = self.db.scalar(select(User).where(User.email == payload["email"]))
        self.assertIsNotNone(user)
        self.assertFalse(user.is_email_verified)
        from app.core.security import verify_password
        self.assertFalse(verify_password(payload['password'], user.hashed_password))
        self.assertEqual(self.db.scalar(select(GymUser.phone).where(GymUser.user_id == user.id, GymUser.gym_id == self.gym.id)), payload['phone'])

    def test_add_staff_existing_user_attach(self):
        # Attach stranger as staff
        payload = {
            "full_name": self.stranger.full_name,
            "email": self.stranger.email,
            "role": "staff",
        }
        resp = self.client.post(
            f"/api/v1/gyms/{self.gym.id}/staff",
            json=payload,
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 201)
        data = resp.json()
        self.assertEqual(data["user_id"], self.stranger.id)
        self.assertEqual(data["role"], "staff")

    def test_add_staff_duplicate_active_conflict(self):
        payload = {
            "full_name": self.trainer.full_name,
            "email": self.trainer.email,
            "role": "trainer",
        }
        resp = self.client.post(
            f"/api/v1/gyms/{self.gym.id}/staff",
            json=payload,
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 409)

    def test_add_staff_trainer_cannot_add(self):
        payload = {
            "full_name": "Unauthorized Add",
            "email": f"unauth-{uuid4().hex}@example.com",
            "role": "trainer",
        }
        resp = self.client.post(
            f"/api/v1/gyms/{self.gym.id}/staff",
            json=payload,
            headers=self.auth_headers(self.trainer_token),
        )
        self.assertEqual(resp.status_code, 403)

    def test_update_staff_status_and_role(self):
        # Deactivate trainer
        resp = self.client.patch(
            f"/api/v1/gyms/{self.gym.id}/staff/{self.gu_trainer.id}",
            json={"is_active": False},
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 200)
        self.assertFalse(resp.json()["is_active"])

        # Change role from trainer to staff
        resp2 = self.client.patch(
            f"/api/v1/gyms/{self.gym.id}/staff/{self.gu_trainer.id}",
            json={"role": "staff", "is_active": True},
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp2.status_code, 200)
        self.assertEqual(resp2.json()["role"], "staff")
        self.assertTrue(resp2.json()["is_active"])

    def test_owner_cannot_deactivate_self(self):
        resp = self.client.patch(
            f"/api/v1/gyms/{self.gym.id}/staff/{self.gu_owner.id}",
            json={"is_active": False},
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 400)

    def test_assign_and_unassign_trainer_to_member(self):
        # Assign trainer to m3
        resp = self.client.post(
            f"/api/v1/gyms/{self.gym.id}/members/{self.m3.id}/assign-trainer",
            json={"trainer_user_id": self.trainer.id},
            headers=self.auth_headers(self.staff_token),
        )
        self.assertEqual(resp.status_code, 200)
        data = resp.json()
        self.assertEqual(data["assigned_trainer_id"], self.trainer.id)
        self.assertEqual(data["assigned_trainer_name"], self.trainer.full_name)

        # Unassign trainer from m3
        resp_unassign = self.client.post(
            f"/api/v1/gyms/{self.gym.id}/members/{self.m3.id}/assign-trainer",
            json={"trainer_user_id": None},
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp_unassign.status_code, 200)
        self.assertIsNone(resp_unassign.json()["assigned_trainer_id"])
        self.assertIsNone(resp_unassign.json()["assigned_trainer_name"])

    def test_get_trainer_trainees(self):
        # Trainer view trainees
        resp = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/trainers/{self.trainer.id}/trainees",
            headers=self.auth_headers(self.trainer_token),
        )
        self.assertEqual(resp.status_code, 200)
        data = resp.json()
        self.assertEqual(data["trainer_user_id"], self.trainer.id)
        self.assertEqual(len(data["trainees"]), 2)

        # Verify active plan snapshot was fetched
        m1_item = next(t for t in data["trainees"] if t["member_id"] == self.m1.id)
        self.assertEqual(m1_item["plan_name"], "Pro Annual Strength")

        # Owner can also view
        resp_owner = self.client.get(
            f"/api/v1/gyms/{self.gym.id}/trainers/{self.trainer.id}/trainees",
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp_owner.status_code, 200)

    def test_remove_staff_unassigns_trainees(self):
        # Both m1 and m2 are assigned to self.trainer.id
        self.assertEqual(self.m1.assigned_trainer_id, self.trainer.id)
        self.assertEqual(self.m2.assigned_trainer_id, self.trainer.id)

        # Delete trainer
        resp = self.client.delete(
            f"/api/v1/gyms/{self.gym.id}/staff/{self.gu_trainer.id}",
            headers=self.auth_headers(self.owner_token),
        )
        self.assertEqual(resp.status_code, 200)

        # Verify gym_user deleted
        gu = self.db.get(GymUser, self.gu_trainer.id)
        self.assertIsNone(gu)

        # Verify trainees got unassigned
        self.db.refresh(self.m1)
        self.db.refresh(self.m2)
        self.assertIsNone(self.m1.assigned_trainer_id)
        self.assertIsNone(self.m2.assigned_trainer_id)


if __name__ == "__main__":
    unittest.main()
