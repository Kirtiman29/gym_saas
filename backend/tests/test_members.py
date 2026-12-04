import io
import os
import unittest
from datetime import date, timedelta
from uuid import uuid4

from fastapi.testclient import TestClient
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.db.session import get_db
from app.main import app
from app.models import (
    AuditLog, AuthSession, Gender, Gym, GymRole, GymUser, Member,
    MemberStatus, User,
)
from app.schemas.member import MemberCreate, MemberUpdate


class MemberSchemaTests(unittest.TestCase):
    def test_valid_member_data(self):
        m = MemberCreate(
            full_name="Rahul Sharma",
            phone="+91 9876543210",
            email="rahul@example.com",
            gender=Gender.MALE,
            date_of_birth=date(1995, 5, 20),
            emergency_contact_name="Sunita Sharma",
            emergency_contact_phone="9876500000",
            address="123 Park Street, Mumbai",
            notes="Prefers morning batch",
        )
        self.assertEqual(m.full_name, "Rahul Sharma")
        self.assertEqual(m.phone, "+91 9876543210")
        self.assertEqual(m.status, MemberStatus.ACTIVE)
        self.assertEqual(m.gender, Gender.MALE)

    def test_invalid_names_and_phone(self):
        for bad in ({"full_name": ""}, {"full_name": "   "}, {"phone": "123"}, {"phone": "abc-def"}):
            with self.subTest(bad=bad), self.assertRaises(ValidationError):
                MemberCreate.model_validate({"full_name": "Test", "phone": "9876543210", **bad})

    def test_future_dob_rejected(self):
        tomorrow = date.today() + timedelta(days=1)
        with self.assertRaises(ValidationError):
            MemberCreate(full_name="Valid", phone="9876543210", date_of_birth=tomorrow)

    def test_custom_member_code_format(self):
        valid = MemberCreate(full_name="Valid", phone="9876543210", member_code="GYM-001")
        self.assertEqual(valid.member_code, "GYM-001")
        with self.assertRaises(ValidationError):
            MemberCreate(full_name="Valid", phone="9876543210", member_code="code with space")


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class MemberAPITests(unittest.TestCase):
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

        owner = User(full_name="Member Owner", email=f"owner-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        staff = User(full_name="Member Staff", email=f"staff-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        trainer = User(full_name="Member Trainer", email=f"trainer-{uuid4().hex}@example.com", hashed_password="test", is_email_verified=True)
        gyms = [Gym(name="Gym Alpha"), Gym(name="Gym Beta"), Gym(name="Gym Unlinked")]

        self.db.add_all([owner, staff, trainer, *gyms])
        self.db.flush()

        self.owner_id = owner.id
        self.staff_id = staff.id
        self.trainer_id = trainer.id
        self.gid, self.other_gid, self.unlinked_gid = [gym.id for gym in gyms]

        self.db.add_all([
            GymUser(user_id=owner.id, gym_id=self.gid, role=GymRole.OWNER),
            GymUser(user_id=staff.id, gym_id=self.gid, role=GymRole.STAFF),
            GymUser(user_id=trainer.id, gym_id=self.gid, role=GymRole.TRAINER),
            GymUser(user_id=owner.id, gym_id=self.other_gid, role=GymRole.OWNER),
        ])

        session_id = uuid4().hex
        self.db.add(AuthSession(id=session_id, user_id=owner.id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()

        self.client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(owner.id, session_id)}"})
        self.addCleanup(self.client.close)
        self.url = f"/api/v1/gyms/{self.gid}/members"

    def create_member(self, **kwargs):
        payload = {"full_name": "Aman Verma", "phone": "9876543210", **kwargs}
        return self.client.post(self.url, json=payload)

    def test_auto_member_code_generation_and_offline_registration(self):
        r1 = self.create_member(full_name="First Member", phone="9876543201")
        self.assertEqual(r1.status_code, 201)
        m1 = r1.json()
        self.assertEqual(m1["member_code"], "MEM-0001")
        self.assertIsNone(m1["user_id"])  # No login account required!

        r2 = self.create_member(full_name="Second Member", phone="9876543202")
        self.assertEqual(r2.status_code, 201)
        m2 = r2.json()
        self.assertEqual(m2["member_code"], "MEM-0002")

    def test_custom_code_and_uniqueness(self):
        r1 = self.create_member(full_name="Custom Code", phone="9876543203", member_code="VIP-99")
        self.assertEqual(r1.status_code, 201)
        self.assertEqual(r1.json()["member_code"], "VIP-99")

        # Duplicate member code in the same gym should be rejected with 409
        r2 = self.create_member(full_name="Duplicate", phone="9876543204", member_code="VIP-99")
        self.assertEqual(r2.status_code, 409)

        # Same member code in another gym is allowed
        r3 = self.client.post(f"/api/v1/gyms/{self.other_gid}/members", json={"full_name": "Other Gym Member", "phone": "9876543205", "member_code": "VIP-99"})
        self.assertEqual(r3.status_code, 201)

    def test_search_filter_and_stats(self):
        self.create_member(full_name="Amit Patel", phone="9811122233", member_code="AP-01")
        self.create_member(full_name="Pooja Sharma", phone="9844455566", member_code="PS-02")
        r3 = self.create_member(full_name="Ravi Kumar", phone="9877788899", member_code="RK-03")
        self.client.patch(f"{self.url}/{r3.json()['id']}", json={"status": "blocked"})

        # Search by name
        res = self.client.get(f"{self.url}?q=pooja")
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertEqual(data["total"], 1)
        self.assertEqual(data["items"][0]["full_name"], "Pooja Sharma")

        # Search by phone
        res = self.client.get(f"{self.url}?q=98111")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["total"], 1)

        # Filter by status
        res = self.client.get(f"{self.url}?status=blocked")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["total"], 1)
        self.assertEqual(res.json()["items"][0]["member_code"], "RK-03")

        # Stats should cover all statuses in gym
        stats = res.json()["stats"]
        self.assertEqual(stats["total"], 3)
        self.assertEqual(stats["active"], 2)
        self.assertEqual(stats["blocked"], 1)
        self.assertEqual(stats["inactive"], 0)

    def test_status_toggle_and_audit(self):
        created = self.create_member(full_name="Audit Test", phone="9800011122").json()
        mid = created["id"]

        # Deactivate
        r = self.client.patch(f"{self.url}/{mid}", json={"status": "inactive"})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["status"], "inactive")

        # Block
        r = self.client.patch(f"{self.url}/{mid}", json={"status": "blocked"})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["status"], "blocked")

        events = self.db.scalars(select(AuditLog.event).where(AuditLog.gym_id == self.gid)).all()
        self.assertIn("member.created", events)
        self.assertIn("member.status_inactive", events)
        self.assertIn("member.status_blocked", events)

    def test_photo_upload_and_delete(self):
        created = self.create_member(full_name="Photo Test", phone="9822233344").json()
        mid = created["id"]

        # 1x1 valid PNG file bytes
        png_bytes = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15c4\x00\x00\x00\nIDATx\x9cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xb4\x00\x00\x00\x00IEND\xaeB`\x82"

        # Invalid mime type rejected
        res = self.client.post(
            f"{self.url}/{mid}/photo",
            files={"file": ("test.txt", io.BytesIO(b"not-an-image"), "text/plain")},
        )
        self.assertEqual(res.status_code, 400)

        # Valid PNG upload
        res = self.client.post(
            f"{self.url}/{mid}/photo",
            files={"file": ("avatar.png", io.BytesIO(png_bytes), "image/png")},
        )
        self.assertEqual(res.status_code, 200)
        photo_url = res.json()["photo_url"]
        self.assertIsNotNone(photo_url)
        self.assertTrue(photo_url.startswith("/api/v1/uploads/members/"))

        # Delete photo
        res = self.client.delete(f"{self.url}/{mid}/photo")
        self.assertEqual(res.status_code, 200)
        self.assertIsNone(res.json()["photo_url"])

    def test_link_user_account(self):
        created = self.create_member(full_name="Unlinked Member", phone="9833344455").json()
        mid = created["id"]

        user = User(
            full_name="App User",
            email=f"app-user-{uuid4().hex}@example.com",
            hashed_password="pw",
            is_email_verified=True,
        )
        self.db.add(user)
        self.db.commit()

        # Link account
        res = self.client.post(f"{self.url}/{mid}/link-account", json={"email": user.email})
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["user_id"], user.id)

        # Unlink account
        res = self.client.delete(f"{self.url}/{mid}/link-account")
        self.assertEqual(res.status_code, 200)
        self.assertIsNone(res.json()["user_id"])

    def test_gym_boundary_isolation(self):
        m = self.create_member(full_name="Gym1 Member", phone="9855566677").json()
        # Other gym cannot read or modify Gym1 member
        other_url = f"/api/v1/gyms/{self.other_gid}/members/{m['id']}"
        self.assertEqual(self.client.get(other_url).status_code, 404)
        self.assertEqual(self.client.patch(other_url, json={"full_name": "Hacked"}).status_code, 404)

    def test_staff_can_manage_and_trainer_can_view(self):
        m = self.create_member(full_name="Role Member", phone="9866677788").json()
        mid = m["id"]

        # Staff session
        staff_session = uuid4().hex
        self.db.add(AuthSession(id=staff_session, user_id=self.staff_id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()
        staff_client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(self.staff_id, staff_session)}"})
        self.addCleanup(staff_client.close)

        # Staff can update member
        res = staff_client.patch(f"{self.url}/{mid}", json={"notes": "Updated by staff"})
        self.assertEqual(res.status_code, 200)

        # Trainer session
        trainer_session = uuid4().hex
        self.db.add(AuthSession(id=trainer_session, user_id=self.trainer_id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()
        trainer_client = TestClient(app, headers={"Authorization": f"Bearer {create_access_token(self.trainer_id, trainer_session)}"})
        self.addCleanup(trainer_client.close)

        # Unassigned members are hidden from trainers.
        self.assertEqual(trainer_client.get(f"{self.url}/{mid}").status_code, 404)
        self.db.get(Member, mid).assigned_trainer_id = self.trainer_id
        self.db.commit()
        # Assigned trainer can view
        self.assertEqual(trainer_client.get(f"{self.url}/{mid}").status_code, 200)
        # Trainer cannot modify
        self.assertEqual(trainer_client.patch(f"{self.url}/{mid}", json={"full_name": "No"}).status_code, 403)
