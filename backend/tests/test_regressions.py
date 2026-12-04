import base64
import json
import os
import unittest
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from unittest.mock import patch
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.config import BACKEND_DIR
from app.core.security import create_access_token, utcnow, verify_password
from app.core.time import business_today
from app.main import app
from app.models import AuditLog, AuthSession, EmailOutbox, GymRole, GymUser, MemberMembership, MembershipStatus, Payment, User
from app.services.mail import cipher
from tests import test_payments
from concurrent.futures import ThreadPoolExecutor
from threading import Barrier, Event
from sqlalchemy import delete
from app.db.session import SessionLocal
from app.models import Gym, Member
from app.models import MemberAttendance, AttendanceStatus, PaymentStatus
from app.core.security import hash_password
from app.services.legacy_staff import secure_legacy_staff
from app.services.memberships import lock_member
from app.api.v1.attendance import auto_checkout_stale_sessions


@unittest.skipUnless(os.getenv('RUN_MYSQL_TESTS') == '1', 'MySQL tests are opt-in')
class OperationRegressions(unittest.TestCase):
    def setUp(self):
        test_payments.PaymentAPITests.setUp(self)
        self.prefix = f'/api/v1/gyms/{self.gid}'

    def client_for(self, user_id):
        sid = uuid4().hex
        self.db.add(AuthSession(id=sid, user_id=user_id, expires_at=utcnow() + timedelta(days=1)))
        self.db.commit()
        client = TestClient(app, headers={'Authorization': 'Bearer ' + create_access_token(user_id, sid)})
        self.addCleanup(client.close)
        return client

    def test_pending_and_refunded_amounts_do_not_count_as_collected(self):
        paid = self.pay('1000').json()
        for state, amount, days in [(PaymentStatus.PENDING, '500', 0), (PaymentStatus.REFUNDED, '250', 0), (PaymentStatus.PENDING, '200', 1)]:
            self.db.add(Payment(gym_id=self.gid, member_id=self.member1.id, membership_id=self.m1.id,
                receipt_number=uuid4().hex, amount_paid=Decimal(amount), total_amount=Decimal('6000'),
                balance_due=Decimal('0'), payment_status=state, payment_date=business_today() + timedelta(days=days)))
        self.db.commit()
        summary = self.client.get(self.base_url + '/analytics/summary').json()
        self.assertEqual([summary[k] for k in ('today_collection', 'this_month_collection', 'total_collected')], ['1000.00'] * 3)
        self.assertEqual(summary['total_outstanding_dues'], '5000.00')
        dues = self.client.get(self.base_url + '/dues/list').json()
        self.assertEqual(dues['total_dues_amount'], '5000.00')
        self.assertEqual(dues['items'][0]['latest_payment_date'], paid['payment_date'])
        overview = self.client.get(self.prefix + '/dashboard/overview').json()
        self.assertEqual(overview['kpis']['total_dues_amount'], '5000.00')
        self.assertEqual(overview['kpis']['today_collection'], '1000.00')
        self.assertEqual(len([x for x in overview['recent_activity'] if x['activity_type'] == 'payment']), 1)
        for path in ('/reports/dues', '/reports/financial'):
            data = self.client.get(self.prefix + path).json()
            self.assertEqual(data.get('total_dues_amount', data.get('total_outstanding_dues')), '5000.00')
        pass_data = self.client.get(f'{self.prefix}/attendance/members/{self.member1.id}/digital-pass').json()
        self.assertEqual(pass_data['balance_due'], '5000.00')

    def test_dues_status_is_date_aware_without_persisting_changes(self):
        for stored, start, end, expected in [
            (MembershipStatus.ACTIVE, -60, -1, 'expired'),
            (MembershipStatus.UPCOMING, -1, 5, 'active'),
            (MembershipStatus.ACTIVE, 1, 30, 'upcoming'),
            (MembershipStatus.FROZEN, -60, -1, 'frozen'),
            (MembershipStatus.CANCELLED, -60, -1, 'cancelled'),
        ]:
            self.m1.status = stored
            self.m1.start_date = business_today() + timedelta(days=start)
            self.m1.end_date = business_today() + timedelta(days=end)
            self.db.commit()
            row = self.client.get(self.base_url + '/dues/list').json()['items'][0]
            self.assertEqual(row['status'], expected)
            self.db.refresh(self.m1)
            self.assertEqual(self.m1.status, stored)

    def test_phone_and_allowed_role_updates_preserve_assignments(self):
        staff = self.db.scalar(select(GymUser).where(GymUser.user_id == self.staff_id, GymUser.gym_id == self.gid))
        self.member1.assigned_trainer_id = self.staff_id
        self.db.commit()
        url = f'{self.prefix}/staff/{staff.id}'
        for change in [{'phone': '9876500123'}, {'role': 'trainer'}, {'role': 'staff'}, {}]:
            response = self.client.patch(url, json=change)
            self.assertEqual(response.status_code, 200, response.text)
            self.db.refresh(self.member1)
            self.assertEqual(self.member1.assigned_trainer_id, self.staff_id)
        self.assertEqual(self.client.patch(url, json={'is_active': False}).status_code, 200)
        self.db.refresh(self.member1)
        self.assertIsNone(self.member1.assigned_trainer_id)

    def test_activity_feed_converts_db_clock_before_sorting(self):
        payment_id = self.pay().json()['id']
        payment = self.db.get(Payment, payment_id)
        payment.created_at = datetime(2026, 10, 28, 15, 30)  # DB wall clock = 10:00 UTC
        self.member1.created_at = datetime(2026, 10, 28, 15, 20)
        self.member2.created_at = datetime(2026, 10, 27, 15, 20)
        attendance = MemberAttendance(gym_id=self.gid, member_id=self.member1.id,
            check_in_time=datetime(2026, 10, 28, 9), check_out_time=datetime(2026, 10, 28, 10, 15),
            attendance_date=business_today(), status=AttendanceStatus.COMPLETED)
        self.db.add(attendance); self.db.commit()
        result = self.client.get(self.prefix + '/dashboard/overview')
        self.assertEqual(result.status_code, 200, result.text)
        events = result.json()['recent_activity']
        self.assertEqual([e['id'] for e in events[:3]], [f'att-{attendance.id}', f'pay-{payment_id}', f'mem-{self.member1.id}'])
        self.assertEqual(events[0]['timestamp'], '2026-10-28T10:15:00Z')
        self.assertEqual(events[1]['timestamp'], '2026-10-28T10:00:00Z')

    def test_legacy_repair_revokes_only_matching_accounts_and_is_repeatable(self):
        def repair(apply):
            return secure_legacy_staff(self.db, apply=apply, user_ids=[self.staff_id, self.owner_id])
        user = self.db.get(User, self.staff_id)
        user.hashed_password = hash_password('AurumClub123!')
        self.db.commit()
        old_client = self.client_for(user.id)
        self.assertEqual(old_client.get('/api/v1/auth/me').status_code, 200)
        self.assertEqual(repair(False), 1)
        self.assertTrue(verify_password('AurumClub123!', user.hashed_password))
        with patch('app.services.mail.deliver_pending') as delivery:
            self.assertEqual(repair(True), 1)
            delivery.assert_not_called()
        self.assertFalse(user.is_email_verified)
        self.assertFalse(verify_password('AurumClub123!', user.hashed_password))
        self.assertEqual(old_client.get('/api/v1/auth/me').status_code, 401)
        self.assertEqual(repair(True), 0)

    def pay(self, amount='1000', key=None, **extra):
        return self.client.post(self.base_url, headers={'Idempotency-Key': key or uuid4().hex}, json={
            'member_id': self.member1.id, 'membership_id': self.m1.id, 'amount_paid': amount, **extra,
        })

    def test_member_and_trainer_read_scopes_cover_details_lists_and_aggregates(self):
        user = User(full_name='Member Login', email=f'{uuid4().hex}@example.com', hashed_password='unused', is_email_verified=True)
        self.db.add(user); self.db.flush()
        self.db.add(GymUser(gym_id=self.gid, user_id=user.id, role=GymRole.MEMBER))
        self.member2.user_id = user.id
        self.member1.assigned_trainer_id = self.trainer_id
        self.db.commit()
        receipt = self.pay().json()
        member = self.client_for(user.id)
        trainer = self.client_for(self.trainer_id)
        for client, allowed, denied in [(member, self.member2.id, self.member1.id), (trainer, self.member1.id, self.member2.id)]:
            listing = client.get(self.prefix + '/members').json()
            self.assertEqual([m['id'] for m in listing['items']], [allowed])
            self.assertEqual(listing['stats']['total'], 1)
            self.assertEqual(client.get(f'{self.prefix}/members/{denied}').status_code, 404)
            self.assertEqual(client.get(f'{self.prefix}/attendance/members/{denied}/stats').status_code, 404)
            self.assertEqual(client.get(f'{self.prefix}/attendance/members/{denied}/digital-pass').status_code, 404)
            self.assertEqual(client.get(self.prefix + '/dashboard/overview').status_code, 403)
        self.assertEqual(member.get(self.base_url).json()['total'], 0)
        self.assertEqual(member.get(self.base_url + '/analytics/summary').json()['total_collected'], '0.00')
        self.assertEqual(member.get(f"{self.base_url}/{receipt['id']}/receipt").status_code, 404)
        self.assertEqual(member.get(f'{self.prefix}/memberships/{self.m1.id}').status_code, 404)
        self.assertEqual(trainer.get(self.base_url).json()['total'], 1)

    def test_payment_retries_are_idempotent_and_reused_keys_cannot_change_amount(self):
        key = uuid4().hex
        first = self.pay(key=key)
        replay = self.pay(key=key)
        self.assertEqual(first.status_code, 201, first.text)
        self.assertEqual(replay.json()['id'], first.json()['id'])
        self.assertEqual(self.pay('2000', key=key).status_code, 409)
        self.assertEqual(self.client.get(self.base_url).json()['total'], 1)
        self.assertEqual(self.pay('5001').status_code, 422)
        self.assertEqual(self.pay('1000', total_amount='9999').status_code, 422)
        self.assertEqual(self.pay('0').status_code, 422)
        self.assertEqual(self.pay('1000', payment_date=str(business_today() + timedelta(days=1))).status_code, 422)

    def test_expired_and_cancelled_balances_stay_in_dues_reports_and_dashboard(self):
        self.pay('1000')
        self.m1.start_date = business_today() - timedelta(days=60)
        self.m1.end_date = business_today() - timedelta(days=1)
        for status in [MembershipStatus.EXPIRED, MembershipStatus.CANCELLED]:
            self.m1.status = status; self.db.commit()
            self.assertEqual(self.client.get(self.base_url + '/dues/list').json()['total_dues_amount'], '5000.00')
            self.assertEqual(self.client.get(self.prefix + '/reports/dues').json()['total_dues_amount'], '5000.00')
            self.assertEqual(self.client.get(self.prefix + '/dashboard/overview').json()['kpis']['total_dues_amount'], '5000.00')

    def test_expiry_filter_uses_dates_before_pagination_without_writing_status(self):
        self.m1.start_date = business_today() - timedelta(days=60)
        self.m1.end_date = business_today() - timedelta(days=1)
        self.m1.status = MembershipStatus.ACTIVE
        self.db.commit()
        result = self.client.get(self.prefix + '/memberships?status=expired&limit=1').json()
        self.assertEqual(result['total'], 1)
        self.assertEqual(result['items'][0]['status'], 'expired')
        self.assertEqual(self.client.get(self.prefix + '/memberships?status=active').json()['total'], 0)

    def test_renewal_overlap_inactive_plan_and_unfreeze_overlap_are_rejected(self):
        url = f'{self.prefix}/memberships/{self.m1.id}'
        self.assertEqual(self.client.post(url + '/renew', json={'start_date': str(self.m1.start_date)}).status_code, 409)
        self.plan.is_active = False; self.db.commit()
        self.assertEqual(self.client.post(url + '/renew', json={}).status_code, 400)
        self.plan.is_active = True
        self.db.add(MemberMembership(gym_id=self.gid, member_id=self.member1.id, plan_id=self.plan.id,
            plan_name_snapshot=self.plan.name, agreed_price=Decimal('6000'), start_date=self.m1.end_date + timedelta(days=1),
            end_date=self.m1.end_date + timedelta(days=90), status=MembershipStatus.UPCOMING))
        self.m1.status = MembershipStatus.FROZEN
        self.m1.frozen_at = business_today() - timedelta(days=2)
        self.db.commit()
        self.assertEqual(self.client.post(url + '/unfreeze').status_code, 409)

    def test_attendance_requires_current_membership_and_commits_audit(self):
        url = self.prefix + '/attendance/punch-in'
        self.assertEqual(self.client.post(url, json={'member_id': self.member2.id}).status_code, 400)
        for state, start, end in [
            (MembershipStatus.FROZEN, -1, 30), (MembershipStatus.ACTIVE, -30, -1),
            (MembershipStatus.UPCOMING, 1, 30), (MembershipStatus.CANCELLED, -1, 30),
        ]:
            self.m1.status = state
            self.m1.start_date = business_today() + timedelta(days=start)
            self.m1.end_date = business_today() + timedelta(days=end)
            self.db.commit()
            self.assertEqual(self.client.post(url, json={'member_id': self.member1.id}).status_code, 400)
        self.m1.status = MembershipStatus.ACTIVE
        self.m1.start_date = business_today(); self.db.commit()
        response = self.client.post(url, json={'member_id': self.member1.id})
        self.assertEqual(response.status_code, 200, response.text)
        self.assertTrue(response.json()['check_in_time'].endswith('Z'))
        self.assertIn('attendance.punch_in', self.db.scalars(select(AuditLog.event).where(AuditLog.gym_id == self.gid)).all())

    def test_real_qr_pass_scans_once_rejects_tampering_and_other_gym(self):
        data = self.client.get(f'{self.prefix}/attendance/members/{self.member1.id}/digital-pass').json()
        self.assertTrue(data['qr_image'].startswith('data:image/svg+xml;base64,'))
        svg = base64.b64decode(data['qr_image'].split(',')[1])
        self.assertGreater(svg.count(b'<rect'), 100)
        url = self.prefix + '/attendance/quick-toggle'
        first = self.client.post(url, json={'qr_token': data['qr_data']})
        again = self.client.post(url, json={'qr_token': data['qr_data']})
        self.assertEqual(first.status_code, 200, first.text)
        self.assertEqual(again.json()['id'], first.json()['id'])
        self.assertEqual(again.json()['status'], 'inside')
        self.assertEqual(self.client.post(url, json={'qr_token': data['qr_data'] + 'corrupt'}).status_code, 400)
        self.assertEqual(self.client.post(f'/api/v1/gyms/{self.other_gid}/attendance/quick-toggle', json={'qr_token': data['qr_data']}).status_code, 400)

    def test_private_photos_require_login_and_row_access(self):
        name = f'test-{uuid4().hex}.png'
        folder = BACKEND_DIR / 'var' / 'uploads' / 'members'
        folder.mkdir(parents=True, exist_ok=True)
        file = folder / name
        file.write_bytes(base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII='))
        self.addCleanup(lambda: file.unlink(missing_ok=True))
        self.member1.photo_url = f'/api/v1/uploads/members/{name}'
        self.db.commit()
        url = self.member1.photo_url
        self.assertEqual(self.client.get(url, headers={'Authorization': ''}).status_code, 401)
        trainer = self.client_for(self.trainer_id)
        self.assertEqual(trainer.get(url).status_code, 404)
        self.member1.assigned_trainer_id = self.trainer_id; self.db.commit()
        response = trainer.get(url)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.headers['cache-control'], 'no-store')

    def test_staff_invitation_sets_password_once_and_persists_phone(self):
        email = f'staff-{uuid4().hex}@example.com'
        with patch('app.services.mail.deliver_pending', return_value=0):
            response = self.client.post(self.prefix + '/staff', json={'full_name': 'New Trainer', 'email': email, 'phone': '9876543210', 'role': 'trainer'})
        self.assertEqual(response.status_code, 201, response.text)
        user = self.db.scalar(select(User).where(User.email == email))
        self.assertFalse(user.is_email_verified)
        self.assertFalse(verify_password('AurumClub123!', user.hashed_password))
        messages = self.db.scalars(select(EmailOutbox).where(EmailOutbox.sent_at.is_(None))).all()
        payloads = [json.loads(cipher().decrypt(row.encrypted_payload.encode())) for row in messages if row.encrypted_payload]
        token = next(p['token'] for p in payloads if p['email'] == email and p['purpose'] == 'staff_setup')
        body = {'token': token, 'new_password': 'MySecurePassword123!'}
        self.assertEqual(self.client.post('/api/v1/auth/reset-password', json=body).status_code, 400)
        self.assertEqual(self.client.post('/api/v1/auth/accept-invitation', json=body).status_code, 200)
        self.assertEqual(self.client.post('/api/v1/auth/accept-invitation', json=body).status_code, 400)
        self.db.refresh(user)
        self.assertTrue(user.is_email_verified)
        self.assertTrue(verify_password(body['new_password'], user.hashed_password))
        record = next(x for x in self.client.get(self.prefix + '/staff').json()['items'] if x['user_id'] == user.id)
        self.assertEqual(record['phone'], '9876543210')


@unittest.skipUnless(os.getenv('RUN_MYSQL_TESTS') == '1', 'MySQL tests are opt-in')
class ConcurrentCollectionTests(unittest.TestCase):
    def setUp(self):
        # Separate connections need committed fixtures; cleanup targets only new IDs.
        with SessionLocal() as db:
            user = User(full_name='Concurrent Test', email=f'concurrency-{uuid4().hex}@example.com', hashed_password='unused', is_email_verified=True)
            gym = Gym(name='Concurrency fixture ' + uuid4().hex)
            db.add_all([user, gym]); db.flush()
            self.uid, self.gid = user.id, gym.id
            member = Member(gym_id=gym.id, full_name='Concurrent Member', member_code='TEST', phone='9876543210')
            db.add_all([member, GymUser(user_id=user.id, gym_id=gym.id, role=GymRole.OWNER)])
            db.flush()
            self.mid = member.id
            membership = MemberMembership(gym_id=gym.id, member_id=member.id, plan_name_snapshot='Test', agreed_price=Decimal('1000'),
                start_date=business_today(), end_date=business_today() + timedelta(days=30), status=MembershipStatus.ACTIVE)
            sid = uuid4().hex
            db.add_all([membership, AuthSession(id=sid, user_id=user.id, expires_at=utcnow() + timedelta(days=1))]); db.flush()
            self.membership_id = membership.id
            self.token = create_access_token(user.id, sid)
            db.commit()
        self.addCleanup(self.clean_fixtures)

    def clean_fixtures(self):
        with SessionLocal() as db:
            db.execute(delete(AuditLog).where(AuditLog.gym_id == self.gid))
            db.execute(delete(Gym).where(Gym.id == self.gid))
            db.execute(delete(User).where(User.id == self.uid))
            db.commit()

    def collect_pair(self, same_key):
        barrier = Barrier(2)
        key = uuid4().hex
        def send(index):
            with TestClient(app) as client:
                barrier.wait(timeout=10)
                return client.post(f'/api/v1/gyms/{self.gid}/payments', headers={
                    'Authorization': 'Bearer ' + self.token,
                    'Idempotency-Key': key if same_key else f'{key}-{index}',
                }, json={'member_id': self.mid, 'membership_id': self.membership_id, 'amount_paid': '700'})
        with ThreadPoolExecutor(max_workers=2) as pool:
            return list(pool.map(send, range(2)))

    def test_simultaneous_retries_create_one_payment(self):
        responses = self.collect_pair(True)
        self.assertEqual([r.status_code for r in responses], [201, 201], [r.text for r in responses])
        self.assertEqual(responses[0].json()['id'], responses[1].json()['id'])

    def test_simultaneous_collections_cannot_overpay(self):
        responses = self.collect_pair(False)
        self.assertEqual(sorted(r.status_code for r in responses), [201, 422], [r.text for r in responses])
        with SessionLocal() as db:
            rows = db.scalars(select(Payment).where(Payment.gym_id == self.gid)).all()
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0].amount_paid, Decimal('700'))

    def test_auto_checkout_rechecks_after_manual_checkout_commits(self):
        now = utcnow().replace(microsecond=0)
        with SessionLocal() as db:
            record = MemberAttendance(gym_id=self.gid, member_id=self.mid,
                check_in_time=now - timedelta(hours=5), attendance_date=business_today(),
                status=AttendanceStatus.INSIDE)
            db.add(record); db.commit()
            record_id = record.id
        selected, manual_done = Event(), Event()

        def pause_before_lock(db, member_id, gym_id):
            selected.set()
            if not manual_done.wait(10):
                raise AssertionError('Manual checkout did not finish')
            return lock_member(db, member_id, gym_id)

        def automatic():
            with SessionLocal() as db:
                return auto_checkout_stale_sessions(db, self.gid)

        with patch('app.api.v1.attendance.lock_member', side_effect=pause_before_lock):
            with ThreadPoolExecutor(max_workers=1) as pool:
                future = pool.submit(automatic)
                try:
                    self.assertTrue(selected.wait(10))
                    with SessionLocal() as db:
                        lock_member(db, self.mid, self.gid)
                        row = db.scalar(select(MemberAttendance).where(MemberAttendance.id == record_id).with_for_update())
                        row.check_out_time = now
                        row.duration_minutes = 300
                        row.status = AttendanceStatus.COMPLETED
                        row.notes = 'Manual checkout preserved'
                        db.commit()
                finally:
                    manual_done.set()
                self.assertEqual(future.result(timeout=10), 0)
        with SessionLocal() as db:
            row = db.get(MemberAttendance, record_id)
            self.assertEqual(row.status, AttendanceStatus.COMPLETED)
            self.assertEqual(row.duration_minutes, 300)
            self.assertEqual(row.notes, 'Manual checkout preserved')
            self.assertEqual(row.check_out_time, now.replace(microsecond=0))
