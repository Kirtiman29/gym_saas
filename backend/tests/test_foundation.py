"""Opt-in MySQL tests use transactions; test rows are always rolled back."""

import os
import unittest
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import delete, select, text
from sqlalchemy.exc import DBAPIError, IntegrityError
from sqlalchemy.orm import Session

from app.main import app
from app.models import Gym, GymRole, GymStatus, GymUser, User


class HealthTests(unittest.TestCase):
    def test_health_endpoint(self):
        with TestClient(app) as client:
            response = client.get("/health")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ok"})


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class MySQLFoundationTests(unittest.TestCase):
    def setUp(self):
        from app.db.session import engine

        connection = engine.connect()
        self.addCleanup(connection.close)
        transaction = connection.begin()
        self.addCleanup(transaction.rollback)
        self.session = Session(
            bind=connection, join_transaction_mode="create_savepoint",
            expire_on_commit=False,
        )
        self.addCleanup(self.session.close)
        self.user = User(
            full_name="Foundation Test",
            email=f"foundation-{uuid4().hex}@example.invalid",
            hashed_password="test-only-not-a-real-password-hash",
        )
        self.gym = Gym(name="Foundation Test Gym")
        self.session.add_all([self.user, self.gym])
        self.session.flush()

    def add_membership(self, **kwargs):
        membership = GymUser(user=self.user, gym=self.gym, **kwargs)
        self.session.add(membership)
        self.session.flush()
        return membership

    def test_defaults_and_bidirectional_relationships(self):
        membership = self.add_membership()
        self.assertEqual(membership.role, GymRole.MEMBER)
        self.assertTrue(membership.is_active)
        self.assertTrue(self.user.is_active)
        self.assertFalse(self.user.is_email_verified)
        self.assertFalse(self.user.is_platform_admin)
        self.assertEqual(self.gym.status, GymStatus.ACTIVE)
        self.assertIsNotNone(membership.created_at)
        self.assertIsNotNone(membership.updated_at)
        self.assertIn(membership, self.user.gym_memberships)
        self.assertIn(membership, self.gym.user_memberships)

    def test_user_can_have_different_roles_in_different_gyms(self):
        self.add_membership(role=GymRole.OWNER)
        other_gym = Gym(name="Another Test Gym")
        self.session.add(GymUser(user=self.user, gym=other_gym, role=GymRole.TRAINER))
        self.session.flush()
        roles = dict(self.session.execute(
            select(GymUser.gym_id, GymUser.role).where(GymUser.user_id == self.user.id)
        ).all())
        self.assertEqual(roles, {self.gym.id: GymRole.OWNER, other_gym.id: GymRole.TRAINER})

    def test_duplicate_membership_rejected(self):
        self.add_membership()
        with self.assertRaises(IntegrityError):
            with self.session.begin_nested():
                self.session.add(GymUser(gym_id=self.gym.id, user_id=self.user.id))
                self.session.flush()

    def test_duplicate_email_rejected_case_insensitively(self):
        with self.assertRaises(IntegrityError):
            with self.session.begin_nested():
                self.session.add(User(
                    full_name="Duplicate", email=self.user.email.upper(),
                    hashed_password="test-only",
                ))
                self.session.flush()

    def test_missing_user_foreign_key_rejected(self):
        with self.assertRaises(IntegrityError):
            with self.session.begin_nested():
                self.session.add(GymUser(gym_id=self.gym.id, user_id=-1))
                self.session.flush()

    def test_missing_gym_foreign_key_rejected(self):
        with self.assertRaises(IntegrityError):
            with self.session.begin_nested():
                self.session.add(GymUser(gym_id=-1, user_id=self.user.id))
                self.session.flush()

    def test_database_rejects_invalid_role(self):
        with self.assertRaises(DBAPIError):
            with self.session.begin_nested():
                self.session.execute(text(
                    "INSERT INTO gym_users (gym_id, user_id, role) "
                    "VALUES (:gym_id, :user_id, :role)"
                ), {"gym_id": self.gym.id, "user_id": self.user.id, "role": "admin"})

    def test_database_rejects_invalid_gym_status(self):
        with self.assertRaises(DBAPIError):
            with self.session.begin_nested():
                self.session.execute(text(
                    "UPDATE gyms SET status = :status WHERE id = :id"
                ), {"status": "invalid", "id": self.gym.id})

    def test_deleting_gym_removes_mapping_but_preserves_user(self):
        self.add_membership()
        self.session.execute(delete(Gym).where(Gym.id == self.gym.id))
        self.assertIsNone(self.session.scalar(
            select(GymUser.id).where(GymUser.gym_id == self.gym.id)
        ))
        self.assertEqual(self.session.scalar(
            select(User.id).where(User.id == self.user.id)
        ), self.user.id)

    def test_deleting_user_removes_mapping_but_preserves_gym(self):
        self.add_membership()
        self.session.execute(delete(User).where(User.id == self.user.id))
        self.assertIsNone(self.session.scalar(
            select(GymUser.id).where(GymUser.user_id == self.user.id)
        ))
        self.assertEqual(self.session.scalar(
            select(Gym.id).where(Gym.id == self.gym.id)
        ), self.gym.id)


if __name__ == "__main__":
    unittest.main()
