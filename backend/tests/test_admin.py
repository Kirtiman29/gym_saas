import os
import unittest
from datetime import datetime, timedelta
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.db.session import get_db
from app.main import app
from app.models import AuditLog, AuthSession, Gym, GymRole, GymStatus, GymUser, MembershipPlan, User


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class AdminAPITests(unittest.TestCase):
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
        self.admin = User(full_name="Platform Admin", email=f"admin-{uuid4().hex}@example.com", hashed_password="never-return-this", is_email_verified=True, is_platform_admin=True)
        self.owner = User(full_name="Gym Owner", email=f"owner-{uuid4().hex}@example.com", hashed_password="never-return-this", is_email_verified=True)
        self.gym = Gym(name="Admin Test Gym", status=GymStatus.SUSPENDED)
        self.other = Gym(name="Other Admin Test Gym", status=GymStatus.INACTIVE)
        self.db.add_all([self.admin, self.owner, self.gym, self.other]); self.db.flush()
        self.membership = GymUser(user_id=self.owner.id, gym_id=self.gym.id, role=GymRole.OWNER, is_active=False)
        self.db.add(self.membership)
        self.plan = MembershipPlan(gym_id=self.gym.id, name="Monthly 100%", price="1500.25", duration_value=1, duration_unit="months", is_active=False)
        self.db.add_all([self.plan, MembershipPlan(gym_id=self.other.id, name="Other plan", price="99", duration_value=30, duration_unit="days")])
        self.db.flush()
        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=self.admin.id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()
        self.client = TestClient(app, headers={"Authorization": "Bearer " + create_access_token(self.admin.id, session_id)})
        self.addCleanup(self.client.close)
        self.base = f"/api/v1/admin/gyms/{self.gym.id}"

    def test_counts_and_status_change(self):
        response = self.client.get("/api/v1/admin/overview")
        self.assertEqual(response.status_code, 200, response.text)
        before = response.json()
        self.assertEqual(before["total"], self.db.scalar(select(func.count()).select_from(Gym)))
        self.assertEqual(before["total"], sum(before[s] for s in ("active", "inactive", "suspended")))
        self.assertEqual(self.client.patch(self.base + "/status", json={"status": "active"}).status_code, 200)
        after = self.client.get("/api/v1/admin/overview").json()
        self.assertEqual(after, {**before, "active": before["active"] + 1, "suspended": before["suspended"] - 1})
        logs = self.client.get("/api/v1/admin/audit-logs", params={"gym_id": self.gym.id, "event": "admin.gym_status_changed"}).json()
        self.assertEqual(logs["total"], 1)
        self.assertEqual(logs["items"][0]["actor_id"], self.admin.id)

    def test_details_include_inactive_owner_without_secrets(self):
        response = self.client.get(self.base)
        self.assertEqual(response.status_code, 200, response.text)
        data = response.json()
        self.assertEqual(data["status"], "suspended")
        self.assertEqual(data["owners"], [{"id": self.owner.id, "full_name": self.owner.full_name, "email": self.owner.email, "is_active": True, "is_email_verified": True, "membership_active": False}])
        self.assertNotIn("hashed_password", response.text)
        self.assertNotIn("never-return-this", response.text)
        self.assertEqual(self.client.get(f"/api/v1/admin/gyms/{self.other.id}").json()["owners"], [])

    def test_plans_scoped_filtered_and_read_only(self):
        url = self.base + "/plans"
        data = self.client.get(url, params={"q": "%", "is_active": False, "limit": 1}).json()
        self.assertEqual(data["total"], 1)
        self.assertEqual(data["items"][0]["id"], self.plan.id)
        self.assertEqual(data["items"][0]["price"], "1500.25")
        self.assertEqual(self.client.get(url, params={"is_active": True}).json()["total"], 0)
        self.assertEqual(self.client.get(url, params={"offset": 1}).json()["items"], [])
        for method in ("post", "patch", "delete"):
            self.assertEqual(getattr(self.client, method)(url).status_code, 405)
        # Platform role does not grant write access through owner routes.
        self.assertEqual(self.client.patch(f"/api/v1/gyms/{self.gym.id}/plans/{self.plan.id}", json={"price": "1"}).status_code, 404)

    def test_all_admin_reads_require_verified_active_platform_admin(self):
        urls = ["/api/v1/admin/overview", self.base, self.base + "/plans", "/api/v1/admin/audit-logs"]
        for url in urls:
            self.assertEqual(self.client.get(url, headers={"Authorization": ""}).status_code, 401)
        for field, value, expected in (("is_platform_admin", False, 403), ("is_email_verified", False, 403), ("is_active", False, 401)):
            setattr(self.admin, field, value); self.db.commit()
            for url in urls:
                with self.subTest(field=field, url=url):
                    self.assertEqual(self.client.get(url).status_code, expected)
            setattr(self.admin, field, True); self.db.commit()

    def test_audit_filters_order_pagination_and_null_references(self):
        stamp = datetime(2040, 1, 2, 12)
        events = [AuditLog(actor_id=self.owner.id, gym_id=self.gym.id, event="plan.updated", created_at=stamp) for _ in range(3)]
        events += [AuditLog(event="system.test", created_at=datetime(2040, 1, 3))]
        self.db.add_all(events); self.db.commit()
        url = "/api/v1/admin/audit-logs"
        filters = {"gym_id": self.gym.id, "actor_id": self.owner.id, "event": "plan.", "date_from": "2040-01-02", "date_to": "2040-01-02", "limit": 2}
        response = self.client.get(url, params=filters)
        self.assertEqual(response.status_code, 200, response.text)
        data = response.json()
        self.assertEqual(data["total"], 3)
        self.assertEqual([row["id"] for row in data["items"]], [events[2].id, events[1].id])
        self.assertEqual(data["items"][0]["actor_name"], "Gym Owner")
        self.assertTrue(data["items"][0]["created_at"].endswith("Z"))
        self.assertEqual(self.client.get(url, params={**filters, "offset": 2}).json()["items"][0]["id"], events[0].id)
        self.assertEqual(self.client.get(url, params={**filters, "event": "%"}).json()["total"], 0)
        null_row = self.client.get(url, params={"event": "system.test", "date_from": "2040-01-03"}).json()["items"][0]
        self.assertIsNone(null_row["actor_name"])
        self.assertIsNone(null_row["gym_name"])
        self.assertEqual(self.client.delete(url).status_code, 405)

    def test_missing_gyms_and_invalid_filters(self):
        missing = self.db.scalar(select(func.max(Gym.id))) + 1
        for suffix in ("", "/plans"):
            self.assertEqual(self.client.get(f"/api/v1/admin/gyms/{missing}{suffix}").status_code, 404)
        for query in ({"limit": 101}, {"offset": -1}, {"gym_id": 0}, {"date_from": "bad"}, {"date_from": "2040-02-01", "date_to": "2040-01-01"}):
            self.assertEqual(self.client.get("/api/v1/admin/audit-logs", params=query).status_code, 422)
