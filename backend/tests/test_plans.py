import os
import unittest
from datetime import timedelta
from decimal import Decimal
from uuid import uuid4

from fastapi.testclient import TestClient
from pydantic import ValidationError
from sqlalchemy import func, select, text
from sqlalchemy.exc import DBAPIError, IntegrityError
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.db.session import get_db
from app.main import app
from app.models import AuditLog, AuthSession, Gym, GymRole, GymStatus, GymUser, MembershipPlan, User
from app.schemas.membership_plan import PlanCreate


class PlanSchemaTests(unittest.TestCase):
    def test_calendar_months_and_fixed_days_are_distinct(self):
        for unit, count in (("months", 1), ("days", 30), ("days", 3650), ("months", 120)):
            plan = PlanCreate(name=" Fitness ", price="1500.25", duration_value=count, duration_unit=unit)
            self.assertEqual(plan.name, "Fitness")
            self.assertEqual(plan.price, Decimal("1500.25"))
            self.assertEqual(plan.duration_unit.value, unit)

    def test_month_limit_and_money_precision(self):
        for change in ({"duration_value": 121}, {"price": "1.001"}, {"price": "NaN"}, {"price": "-1"}, {"name": "  "}, {"duration_value": True}):
            with self.subTest(change=change), self.assertRaises(ValidationError):
                PlanCreate.model_validate({"name": "Plan", "price": "100", "duration_value": 1, "duration_unit": "months", **change})


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class PlanAPITests(unittest.TestCase):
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
        user = User(full_name="Plan Owner", email=f"plan-{uuid4().hex}@example.com", hashed_password="test-only", is_email_verified=True)
        gyms = [Gym(name="Plan Test Gym"), Gym(name="Second Test Gym"), Gym(name="Unlinked Gym")]
        self.db.add_all([user, *gyms]); self.db.flush()
        self.uid = user.id
        self.gid, self.other_gid, self.unlinked_gid = [gym.id for gym in gyms]
        self.db.add_all([GymUser(user_id=user.id, gym_id=gyms[i].id, role=GymRole.OWNER) for i in (0, 1)])
        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=user.id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()
        self.client = TestClient(app, headers={"Authorization": "Bearer " + create_access_token(user.id, session_id)})
        self.addCleanup(self.client.close)
        self.url = f"/api/v1/gyms/{self.gid}/plans"

    def create(self, **kwargs):
        return self.client.post(self.url, json={"name": "Monthly Fitness", "price": "1500.25", "duration_value": 1, "duration_unit": "months", **kwargs})

    def test_presets_custom_and_exact_price(self):
        for count in (1, 3, 6, 12):
            response = self.create(name=f"Plan {count}", duration_value=count)
            self.assertEqual(response.status_code, 201, response.text)
            data = response.json()
            self.assertEqual(data["price"], "1500.25")
            self.assertEqual(data["currency"], "INR")
            self.assertEqual(data["gym_id"], self.gid)
            self.assertTrue(data["is_active"])
            self.assertEqual(self.client.get(f"{self.url}/{data['id']}").status_code, 200)
        response = self.create(name="45-day pass", duration_unit="days", duration_value=45, price="0")
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.json()["duration_unit"], "days")

    def test_edit_toggle_and_history_preservation(self):
        data = self.create().json()
        url = f"{self.url}/{data['id']}"
        updated = self.client.patch(url, json={"name": "Gold", "price": "2000.50", "description": "Includes classes"})
        self.assertEqual(updated.status_code, 200, updated.text)
        self.assertEqual(updated.json()["price"], "2000.50")
        for active in (False, True):
            self.assertEqual(self.client.patch(url, json={"is_active": active}).status_code, 200)
            self.assertEqual(self.client.get(url).json()["is_active"], active)
        self.assertEqual(self.client.delete(url).status_code, 405)
        events = self.db.scalars(select(AuditLog.event).where(AuditLog.gym_id == self.gid)).all()
        self.assertIn("plan.created", events)
        self.assertIn("plan.deactivated", events)
        self.assertIn("plan.activated", events)

    def test_duplicate_names_per_gym_and_failed_update_rollback(self):
        first = self.create().json()
        self.assertEqual(self.create(name="monthly fitness").status_code, 409)
        second = self.create(name="Other").json()
        response = self.client.patch(f"{self.url}/{second['id']}", json={"name": first['name'], "price": "999"})
        self.assertEqual(response.status_code, 409)
        self.assertEqual(self.client.get(f"{self.url}/{second['id']}").json()["price"], "1500.25")
        payload = {"name": first['name'], "price": "99", "duration_value": 1, "duration_unit": "months"}
        self.assertEqual(self.client.post(f"/api/v1/gyms/{self.other_gid}/plans", json=payload).status_code, 201)
        self.assertEqual(self.client.get(self.url).json()["total"], 2)

    def test_plan_id_cannot_cross_gym_boundary_even_for_same_owner(self):
        plan = self.create().json()
        other_url = f"/api/v1/gyms/{self.other_gid}/plans/{plan['id']}"
        self.assertEqual(self.client.get(other_url).status_code, 404)
        self.assertEqual(self.client.patch(other_url, json={"price": "1"}).status_code, 404)
        self.assertEqual(self.client.get(f"/api/v1/gyms/{self.other_gid}/plans").json()["total"], 0)
        self.assertEqual(self.client.get(f"/api/v1/gyms/{self.unlinked_gid}/plans").status_code, 404)

    def test_nonowners_read_but_cannot_manage_even_with_platform_flag(self):
        plan = self.create().json()
        for role in (GymRole.TRAINER, GymRole.STAFF, GymRole.MEMBER):
            mapping = self.db.scalar(select(GymUser).where(GymUser.gym_id == self.gid, GymUser.user_id == self.uid))
            mapping.role = role
            self.db.get(User, self.uid).is_platform_admin = True
            self.db.commit()
            with self.subTest(role=role):
                self.assertEqual(self.client.get(self.url).status_code, 200)
                self.assertEqual(self.create().status_code, 403)
                self.assertEqual(self.client.patch(f"{self.url}/{plan['id']}", json={"is_active": False}).status_code, 403)

    def test_restricted_membership_gym_and_account(self):
        for status in (GymStatus.INACTIVE, GymStatus.SUSPENDED):
            self.db.get(Gym, self.gid).status = status; self.db.commit()
            self.assertEqual(self.client.get(self.url).status_code, 403)
            self.assertEqual(self.create().status_code, 403)
        self.db.get(Gym, self.gid).status = GymStatus.ACTIVE
        mapping = self.db.scalar(select(GymUser).where(GymUser.gym_id == self.gid, GymUser.user_id == self.uid))
        mapping.is_active = False; self.db.commit()
        self.assertEqual(self.client.get(self.url).status_code, 404)
        self.db.get(User, self.uid).is_email_verified = False; self.db.commit()
        self.assertEqual(self.client.get(self.url).status_code, 403)
        self.db.get(User, self.uid).is_active = False; self.db.commit()
        self.assertEqual(self.client.get(self.url).status_code, 401)

    def test_filters_literal_search_and_pagination(self):
        for name in ("Gold", "Silver", "100% Access"):
            self.assertEqual(self.create(name=name).status_code, 201)
        self.create(name="Archived", is_active=False)
        first = self.client.get(self.url, params={"limit": 2}).json()
        second = self.client.get(self.url, params={"offset": 2, "limit": 2}).json()
        self.assertEqual(first["total"], 4)
        self.assertFalse({p['id'] for p in first['items']} & {p['id'] for p in second['items']})
        self.assertEqual(self.client.get(self.url, params={"is_active": "false"}).json()["total"], 1)
        self.assertEqual(self.client.get(self.url, params={"q": "%"}).json()["total"], 1)
        self.assertEqual(self.client.get(self.url, params={"q": "gOlD"}).json()["total"], 1)

    def test_invalid_payloads_and_merged_duration(self):
        for change in ({"name": " "}, {"price": "-0.01"}, {"price": "100000000"}, {"price": "10.001"}, {"duration_value": 0}, {"duration_value": 1.5}, {"duration_value": 121}, {"duration_unit": "years"}, {"gym_id": self.other_gid}, {"is_active": "yes"}):
            with self.subTest(change=change):
                self.assertEqual(self.create(**change).status_code, 422)
        plan = self.create(duration_unit="days", duration_value=365).json()
        url = f"{self.url}/{plan['id']}"
        self.assertEqual(self.client.patch(url, json={"duration_unit": "months"}).status_code, 422)
        self.assertEqual(self.client.get(url).json()["duration_unit"], "days")
        for change in ({}, {"price": None}, {"name": None}, {"is_active": None}, {"gym_id": self.other_gid}):
            self.assertEqual(self.client.patch(url, json=change).status_code, 422)
        self.assertEqual(self.client.patch(url, json={"duration_value": 12, "duration_unit": "months", "description": None}).status_code, 200)

    def test_database_constraints_reject_invalid_direct_writes(self):
        plan = self.create().json()
        for column, value in (("price", -1), ("duration_value", 0), ("duration_value", 121)):
            with self.subTest(column=column, value=value):
                with self.assertRaises(DBAPIError) as caught:
                    with self.db.begin_nested():
                        self.db.execute(text(f"UPDATE membership_plans SET {column} = :value WHERE id = :id"), {"value": value, "id": plan['id']})
                self.assertEqual(caught.exception.orig.args[0], 3819)  # MySQL CHECK violation
        with self.assertRaises(IntegrityError):
            with self.db.begin_nested():
                self.db.add(MembershipPlan(gym_id=-1, name="Orphan", price=Decimal("0"), duration_value=1, duration_unit="months"))
                self.db.flush()


if __name__ == "__main__":
    unittest.main()
