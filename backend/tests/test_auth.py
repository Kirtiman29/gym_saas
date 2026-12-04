import os
import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import patch
from uuid import uuid4

import jwt
from fastapi.testclient import TestClient
from sqlalchemy import func, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.security import create_access_token, decode_access_token, hash_password, token_digest, utcnow, verify_password
from app.db.session import get_db
from app.main import app
from app.models import ActionToken, AuditLog, AuthSession, EmailOutbox, Gym, GymRole, GymStatus, GymUser, RefreshToken, User
from app.services import mail

PASSWORD = "TestPassword-12345"


class SecurityTests(unittest.TestCase):
    def test_argon2_hash_verification_and_wrong_password(self):
        hashed = hash_password(PASSWORD)
        self.assertTrue(hashed.startswith("$argon2id$"))
        self.assertTrue(verify_password(PASSWORD, hashed))
        self.assertFalse(verify_password("wrong", hashed))
        self.assertFalse(verify_password(PASSWORD, "invalid-hash"))

    def test_expired_access_token_rejected(self):
        claims = decode_access_token(create_access_token(1, "a" * 32))
        claims["exp"] = datetime.now(timezone.utc) - timedelta(seconds=1)
        raw = jwt.encode(claims, settings.JWT_SECRET.get_secret_value(), algorithm="HS256")
        with self.assertRaises(jwt.ExpiredSignatureError):
            decode_access_token(raw)

    def test_missing_claim_and_wrong_audience_rejected(self):
        for change in ("missing", "audience", "type"):
            claims = decode_access_token(create_access_token(1, "a" * 32))
            if change == "missing":
                del claims["exp"]
            elif change == "audience":
                claims["aud"] = "other-api"
            else:
                claims["type"] = "refresh"
            raw = jwt.encode(claims, settings.JWT_SECRET.get_secret_value(), algorithm="HS256")
            with self.subTest(change=change), self.assertRaises(jwt.InvalidTokenError):
                decode_access_token(raw)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class AuthAPITests(unittest.TestCase):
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
        self.messages = []
        sender = patch("app.services.mail.send_message", side_effect=lambda message_id, payload: self.messages.append(payload.copy()))
        sender.start()
        self.addCleanup(sender.stop)
        self.client = TestClient(app, client=(uuid4().hex, 50000))
        self.addCleanup(self.client.close)
        self.email = f"owner-{uuid4().hex}@example.com"

    def register(self, email=None):
        return self.client.post("/api/v1/auth/register", json={
            "full_name": "Test Owner", "email": email or self.email,
            "password": PASSWORD, "gym": {"name": "Test Gym"},
        })

    def login(self, email=None, password=PASSWORD):
        response = self.client.post("/api/v1/auth/login", json={"email": email or self.email, "password": password})
        self.assertEqual(response.status_code, 200, response.text)
        return response.json()

    def headers(self, pair):
        return {"Authorization": "Bearer " + pair["access_token"]}

    def verified_owner(self):
        response = self.register()
        self.assertEqual(response.status_code, 201, response.text)
        info = response.json()
        token = self.messages[-1]["token"]
        self.assertEqual(self.client.post("/api/v1/auth/verify-email", json={"token": token}).status_code, 200)
        return info, self.login()

    def test_registration_creates_owner_and_hides_credentials(self):
        response = self.register()
        self.assertEqual(response.status_code, 201, response.text)
        data = response.json()
        user = self.db.get(User, data["user"]["id"])
        self.assertTrue(verify_password(PASSWORD, user.hashed_password))
        self.assertNotIn("hashed_password", data["user"])
        self.assertNotIn(PASSWORD, response.text)
        self.assertFalse(user.is_platform_admin)
        membership = self.db.scalar(select(GymUser).where(GymUser.user_id == user.id))
        self.assertEqual(membership.role, GymRole.OWNER)
        self.assertEqual(membership.gym_id, data["gym"]["id"])
        raw = self.messages[-1]["token"]
        action = self.db.scalar(select(ActionToken).where(ActionToken.user_id == user.id))
        self.assertEqual(action.token_hash, token_digest(raw))
        self.assertNotIn(raw, response.text)

    def test_duplicate_registration_does_not_add_gym(self):
        self.assertEqual(self.register().status_code, 201)
        before = self.db.scalar(select(func.count()).select_from(Gym))
        self.assertEqual(self.register(self.email.upper()).status_code, 409)
        self.assertEqual(self.db.scalar(select(func.count()).select_from(Gym)), before)

    def test_registration_failure_rolls_back_user_gym_and_mapping(self):
        before = {model: self.db.scalar(select(func.count()).select_from(model)) for model in (User, Gym, GymUser)}
        self.db.rollback()
        with patch("app.services.auth.issue_action", side_effect=SQLAlchemyError("simulated failure")):
            response = self.register()
        self.assertEqual(response.status_code, 503)
        for model, count in before.items():
            self.assertEqual(self.db.scalar(select(func.count()).select_from(model)), count)

    def test_public_signup_rejects_admin_role_and_weak_password(self):
        data = {"full_name": "Owner", "email": self.email, "password": "short-secret", "gym": {"name": "Gym"}, "is_platform_admin": True}
        response = self.client.post("/api/v1/auth/register", json=data)
        self.assertEqual(response.status_code, 422)
        self.assertNotIn("short-secret", response.text)
        data.pop("is_platform_admin")
        data["password"] = PASSWORD
        data["gym"]["status"] = "active"
        self.assertEqual(self.client.post("/api/v1/auth/register", json=data).status_code, 422)

    def test_login_generic_errors_and_safe_profile(self):
        self.register()
        wrong = self.client.post("/api/v1/auth/login", json={"email": self.email, "password": "wrong"})
        missing = self.client.post("/api/v1/auth/login", json={"email": "missing@example.com", "password": "wrong"})
        self.assertEqual(wrong.status_code, 401)
        self.assertEqual(wrong.json(), missing.json())
        pair = self.login()
        response = self.client.get("/api/v1/auth/me", headers=self.headers(pair))
        self.assertEqual(response.status_code, 200)
        self.assertNotIn("hashed_password", response.text)
        self.assertEqual(response.headers["cache-control"], "no-store")

    def test_unverified_user_cannot_access_gyms(self):
        self.register()
        pair = self.login()
        self.assertEqual(self.client.get("/api/v1/gyms", headers=self.headers(pair)).status_code, 403)

    def test_verification_is_single_use_and_purpose_bound(self):
        self.register()
        raw = self.messages[-1]["token"]
        self.assertEqual(self.client.post("/api/v1/auth/reset-password", json={"token": raw, "new_password": PASSWORD}).status_code, 400)
        self.assertEqual(self.client.post("/api/v1/auth/verify-email", json={"token": raw}).status_code, 200)
        self.assertEqual(self.client.post("/api/v1/auth/verify-email", json={"token": raw}).status_code, 400)

    def test_verification_resend_invalidates_previous_token(self):
        self.register()
        old = self.messages[-1]["token"]
        self.client.post("/api/v1/auth/verification-email", json={"email": self.email})
        new = self.messages[-1]["token"]
        self.assertNotEqual(old, new)
        self.assertEqual(self.client.post("/api/v1/auth/verify-email", json={"token": old}).status_code, 400)
        self.assertEqual(self.client.post("/api/v1/auth/verify-email", json={"token": new}).status_code, 200)

    def test_expired_action_token_rejected(self):
        self.register()
        raw = self.messages[-1]["token"]
        token = self.db.scalar(select(ActionToken).where(ActionToken.token_hash == token_digest(raw)))
        token.expires_at = utcnow() - timedelta(seconds=10)
        self.db.commit()
        self.assertEqual(self.client.post("/api/v1/auth/verify-email", json={"token": raw}).status_code, 400)

    def test_refresh_rotates_and_replay_revokes_entire_session(self):
        self.register()
        pair = self.login()
        response = self.client.post("/api/v1/auth/refresh", json={"refresh_token": pair["refresh_token"]})
        self.assertEqual(response.status_code, 200, response.text)
        new = response.json()
        self.assertNotEqual(pair["refresh_token"], new["refresh_token"])
        self.assertEqual(self.client.get("/api/v1/auth/me", headers=self.headers(new)).status_code, 200)
        self.assertEqual(self.client.post("/api/v1/auth/refresh", json={"refresh_token": pair["refresh_token"]}).status_code, 401)
        self.assertEqual(self.client.get("/api/v1/auth/me", headers=self.headers(new)).status_code, 401)
        self.assertEqual(self.client.post("/api/v1/auth/refresh", json={"refresh_token": new["refresh_token"]}).status_code, 401)

    def test_expired_refresh_rejected(self):
        self.register()
        pair = self.login()
        token = self.db.scalar(select(RefreshToken).where(RefreshToken.token_hash == token_digest(pair["refresh_token"])))
        token.expires_at = utcnow() - timedelta(seconds=10)
        self.db.commit()
        self.assertEqual(self.client.post("/api/v1/auth/refresh", json={"refresh_token": pair["refresh_token"]}).status_code, 401)

    def test_logout_revokes_access_and_refresh(self):
        self.register()
        pair = self.login()
        self.assertEqual(self.client.post("/api/v1/auth/logout", headers=self.headers(pair)).status_code, 200)
        self.assertEqual(self.client.get("/api/v1/auth/me", headers=self.headers(pair)).status_code, 401)
        self.assertEqual(self.client.post("/api/v1/auth/refresh", json={"refresh_token": pair["refresh_token"]}).status_code, 401)

    def test_logout_all_revokes_other_sessions(self):
        self.register()
        first, second = self.login(), self.login()
        self.assertEqual(self.client.post("/api/v1/auth/logout-all", headers=self.headers(first)).status_code, 200)
        self.assertEqual(self.client.get("/api/v1/auth/me", headers=self.headers(second)).status_code, 401)

    def test_password_reset_revokes_sessions_and_is_single_use(self):
        self.register()
        pair = self.login()
        self.client.post("/api/v1/auth/forgot-password", json={"email": self.email})
        raw = self.messages[-1]["token"]
        payload = {"token": raw, "new_password": "ChangedPassword-12345"}
        self.assertEqual(self.client.post("/api/v1/auth/reset-password", json=payload).status_code, 200)
        self.assertEqual(self.client.post("/api/v1/auth/reset-password", json=payload).status_code, 400)
        self.assertEqual(self.client.get("/api/v1/auth/me", headers=self.headers(pair)).status_code, 401)
        self.assertEqual(self.client.post("/api/v1/auth/refresh", json={"refresh_token": pair["refresh_token"]}).status_code, 401)
        self.assertEqual(self.client.post("/api/v1/auth/login", json={"email": self.email, "password": PASSWORD}).status_code, 401)
        self.login(password="ChangedPassword-12345")

    def test_forgot_password_does_not_reveal_account_existence(self):
        self.register()
        existing = self.client.post("/api/v1/auth/forgot-password", json={"email": self.email})
        missing = self.client.post("/api/v1/auth/forgot-password", json={"email": "missing@example.com"})
        self.assertEqual(existing.status_code, 200)
        self.assertEqual(existing.json(), missing.json())

    def test_owner_updates_only_own_gym_and_cannot_set_status(self):
        info, pair = self.verified_owner()
        other = self.register(f"other-{uuid4().hex}@example.com").json()
        headers = self.headers(pair)
        own_id, other_id = info["gym"]["id"], other["gym"]["id"]
        listing = self.client.get("/api/v1/gyms", headers=headers).json()
        self.assertEqual([item["gym"]["id"] for item in listing], [own_id])
        self.assertEqual(self.client.get(f"/api/v1/gyms/{other_id}", headers=headers).status_code, 404)
        self.assertEqual(self.client.patch(f"/api/v1/gyms/{other_id}", headers=headers, json={"name": "Stolen"}).status_code, 404)
        response = self.client.patch(f"/api/v1/gyms/{own_id}", headers=headers, json={"name": "Updated", "logo_url": "https://example.com/logo.png"})
        self.assertEqual(response.status_code, 200, response.text)
        self.assertEqual(response.json()["name"], "Updated")
        self.assertEqual(self.client.patch(f"/api/v1/gyms/{own_id}", headers=headers, json={"status": "active"}).status_code, 422)
        self.assertEqual(self.client.patch(f"/api/v1/gyms/{own_id}", headers=headers, json={"name": None}).status_code, 422)

    def test_trainer_staff_and_member_cannot_update_gym(self):
        info, pair = self.verified_owner()
        for role in (GymRole.TRAINER, GymRole.STAFF, GymRole.MEMBER):
            membership = self.db.scalar(select(GymUser).where(GymUser.user_id == info["user"]["id"]))
            membership.role = role
            self.db.commit()
            with self.subTest(role=role):
                url = f"/api/v1/gyms/{info['gym']['id']}"
                self.assertEqual(self.client.get(url, headers=self.headers(pair)).status_code, 200)
                self.assertEqual(self.client.patch(url, headers=self.headers(pair), json={"name": "Denied"}).status_code, 403)

    def test_inactive_membership_and_suspended_gym_denied(self):
        info, pair = self.verified_owner()
        url = f"/api/v1/gyms/{info['gym']['id']}"
        gym = self.db.get(Gym, info["gym"]["id"])
        gym.status = GymStatus.SUSPENDED
        self.db.commit()
        self.assertEqual(self.client.get(url, headers=self.headers(pair)).status_code, 403)
        gym = self.db.get(Gym, info["gym"]["id"])
        gym.status = GymStatus.ACTIVE
        membership = self.db.scalar(select(GymUser).where(GymUser.user_id == info["user"]["id"]))
        membership.is_active = False
        self.db.commit()
        self.assertEqual(self.client.get(url, headers=self.headers(pair)).status_code, 404)

    def test_inactive_user_cannot_login_refresh_or_use_access(self):
        info, pair = self.verified_owner()
        self.db.get(User, info["user"]["id"]).is_active = False
        self.db.commit()
        self.assertEqual(self.client.get("/api/v1/auth/me", headers=self.headers(pair)).status_code, 401)
        self.assertEqual(self.client.post("/api/v1/auth/refresh", json={"refresh_token": pair["refresh_token"]}).status_code, 401)
        self.assertEqual(self.client.post("/api/v1/auth/login", json={"email": self.email, "password": PASSWORD}).status_code, 401)

    def test_platform_admin_routes_require_separate_flag(self):
        info, pair = self.verified_owner()
        headers = self.headers(pair)
        self.assertEqual(self.client.get("/api/v1/admin/gyms", headers=headers).status_code, 403)
        self.db.get(User, info["user"]["id"]).is_platform_admin = True
        self.db.commit()
        self.assertEqual(self.client.get("/api/v1/admin/gyms", headers=headers).status_code, 200)
        url = f"/api/v1/admin/gyms/{info['gym']['id']}/status"
        self.assertEqual(self.client.patch(url, headers=headers, json={"status": "suspended"}).status_code, 200)
        self.assertEqual(self.client.patch(url, headers=headers, json={"status": "active"}).status_code, 200)

    def test_ip_rate_limit_returns_retry_after(self):
        with patch.object(settings, "AUTH_RATE_LIMIT", 2):
            for number in range(2):
                self.assertEqual(self.client.post("/api/v1/auth/login", json={"email": f"none{number}@example.com", "password": "wrong"}).status_code, 401)
            response = self.client.post("/api/v1/auth/login", json={"email": "none3@example.com", "password": "wrong"})
            self.assertEqual(response.status_code, 429)
            self.assertGreater(int(response.headers["retry-after"]), 0)

    def test_account_rate_limit_applies_across_clients(self):
        with patch.object(settings, "ACCOUNT_RATE_LIMIT", 1):
            data = {"email": self.email, "password": "wrong"}
            self.assertEqual(self.client.post("/api/v1/auth/login", json=data).status_code, 401)
            with TestClient(app, client=(uuid4().hex, 50000)) as other:
                self.assertEqual(other.post("/api/v1/auth/login", json=data).status_code, 429)

    def test_failed_email_is_encrypted_and_retryable(self):
        with patch("app.services.mail.send_message", side_effect=OSError("mail unavailable")):
            response = self.register()
        self.assertEqual(response.status_code, 201)
        row = self.db.scalar(select(EmailOutbox).where(EmailOutbox.sent_at.is_(None)).order_by(EmailOutbox.id.desc()))
        self.assertNotIn(self.email, row.encrypted_payload)
        self.assertNotIn("token", row.encrypted_payload)
        message_id = row.id
        self.assertEqual(mail.deliver_pending(self.db, [message_id]), 1)
        row = self.db.get(EmailOutbox, message_id)
        self.assertEqual(row.encrypted_payload, "")
        self.assertIsNotNone(row.sent_at)
        self.assertEqual(len(self.messages), 1)

    def test_audit_events_are_recorded_without_secrets(self):
        info, pair = self.verified_owner()
        self.client.post("/api/v1/auth/logout", headers=self.headers(pair))
        events = self.db.scalars(select(AuditLog.event).where(AuditLog.actor_id == info["user"]["id"])).all()
        self.assertIn("owner.registered", events)
        self.assertIn("auth.login", events)
        self.assertIn("auth.logout", events)
        self.assertNotIn(PASSWORD, str(events))

    def test_missing_forged_and_wrong_kind_bearer_rejected(self):
        self.register()
        pair = self.login()
        for raw in (None, "not-a-jwt", pair["refresh_token"]):
            headers = {"Authorization": "Bearer " + raw} if raw else {}
            self.assertEqual(self.client.get("/api/v1/auth/me", headers=headers).status_code, 401)
        claims = decode_access_token(pair["access_token"])
        forged = jwt.encode(claims, "x" * 48, algorithm="HS256")
        self.assertEqual(self.client.get("/api/v1/auth/me", headers={"Authorization": "Bearer " + forged}).status_code, 401)


if __name__ == "__main__":
    unittest.main()
