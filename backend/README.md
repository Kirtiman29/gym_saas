# Gym SaaS Backend

Phase 1 implements the FastAPI health endpoint, MySQL foundation, owner
registration, authentication, token sessions, email verification/password reset,
gym APIs, tenant/role checks, audit logging and database-backed rate limits.

## Local setup (PowerShell, Python 3.11)

Run from `C:\gym-saas\backend`:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements-dev.txt
```

Create the `gym_saas` database in your existing local MySQL connection if it does
not exist. For a new checkout, copy `.env.example` to `.env` and fill in your local
credentials. Do not overwrite an already configured `.env`. Secrets are ignored
by Git; Alembic reads the same settings without credentials in `alembic.ini`.

Set `JWT_SECRET` to a unique random value of at least 32 characters. Generate one
locally with `python -c "import secrets; print(secrets.token_urlsafe(48))"` and keep
it in `.env`. Never share the secret or use the example placeholder.

```powershell
python -m alembic upgrade head
python -m alembic current
python -m uvicorn app.main:app --reload
```

- Health: http://127.0.0.1:8000/health (`{"status":"ok"}`; process liveness only).
- API docs: http://127.0.0.1:8000/docs
- Entrypoint: `app/main.py` (run `app.main:app` from the backend directory).

## Database design

- `users`: globally unique email, password hash, active/verified flags and a
  separate platform-admin flag. New users default to non-admin and unverified.
- `gyms`: gym details with active, inactive or suspended status.
- `gym_users`: one mapping per `(gym_id, user_id)`, an active flag and one role
  per gym: owner, trainer, staff or member. A user can have different roles in
  different gyms. Membership-plan and fees records will be separate modules.
- Foreign keys reject missing users/gyms. Deleting a user or gym cascades only
  its membership mappings; it does not delete the other entity.
- Tables use InnoDB and `utf8mb4_unicode_ci`; user emails are case-insensitively
  unique. The composite unique index supports gym lookups, and a user index
  supports listing a user's gyms.
- Timestamps use the database session clock. `updated_at` is maintained for
  SQLAlchemy updates; raw SQL updates must set it explicitly if required.
- `get_db()` closes request sessions. Write services must explicitly commit
  successful transactions; uncommitted changes roll back on close.

Gym endpoints enforce active user/session, verified email and an active gym
membership. The detail/update endpoints also require an active gym. Listing a
user's linked gyms includes suspended/inactive status to explain blocked access.
Nonmembers receive 404; a member without the required role receives 403.

## Authentication and permissions

All API endpoints below are under `/api/v1`:

| Method and path | Purpose |
| --- | --- |
| `POST /auth/register` | Atomically create user, gym and owner mapping; queue verification |
| `POST /auth/login` | JSON email/password login; return access and refresh tokens |
| `POST /auth/refresh` | Rotate an opaque refresh token |
| `POST /auth/logout` | Revoke the current session |
| `POST /auth/logout-all` | Revoke all of the current user's sessions |
| `GET /auth/me` | Current user's safe profile |
| `POST /auth/verification-email` | Request a new verification email by email address |
| `POST /auth/verify-email` | Consume a verification token |
| `POST /auth/forgot-password` | Request password reset by email address |
| `POST /auth/reset-password` | Consume reset token and set `new_password` |
| `GET /gyms` | Paginated active memberships and linked gym details |
| `GET /gyms/{gym_id}` | Read an active gym as an active member |
| `PATCH /gyms/{gym_id}` | Owner-only name/contact/address/logo URL update |
| `GET /admin/gyms` | Verified platform-admin-only paginated gym listing |
| `PATCH /admin/gyms/{gym_id}/status` | Platform admin activates/inactivates/suspends gym |

Owners, trainers, staff and members can read their own active gyms. Only owners
can update gym profiles. Platform admins use separate admin routes; the admin
flag does not bypass membership on ordinary gym endpoints. Public inputs forbid
extra fields, so signup cannot set roles/admin status and gym updates cannot
change ownership/status. Staff management and more granular operational
permissions are implemented alongside the corresponding later modules.

- Passwords: Argon2id hashes; signup/reset accept 12-128 characters.
- Access JWTs: HS256 with fixed issuer/audience, required expiry/type/session
  claims and a 15-minute default lifetime. No roles are trusted from tokens.
- Refresh tokens: random opaque values; only SHA-256 digests are stored. Each
  token can be used once. Reusing a consumed token revokes its entire session.
  Clients must serialize refresh requests, not send concurrent refreshes.
- Sessions: maximum 30 days by default. Refresh rotation does not extend that
  deadline. Every protected request checks the database session and active user.
  Logout and reset therefore invalidate access JWTs immediately as well as
  refresh tokens. A normal logout affects only its own session; logout-all and
  password reset revoke every session for that user.
- Verification/reset: hashed, expiring, purpose-bound, single-use tokens. Requesting
  a replacement invalidates older tokens of the same purpose. Reset does not
  automatically verify an email address.
- Unverified users can log in and inspect `/auth/me`, but cannot access gym/admin
  endpoints until email verification succeeds.
- Auth endpoints use MySQL atomic rate-limit buckets, shared across API workers:
  30 requests per IP/path/minute and 10 per email/action/minute by default.
  Responses include `429` and `Retry-After`; expired buckets are removed.
- Rate-limit identities are HMAC digests. Audit records contain event names and
  actor/gym IDs, never passwords or tokens. Validation errors omit input values,
  database errors return generic 503 responses, and API responses use `no-store`.

## Try the flow in Swagger

1. Start the server and open `/docs`.
2. Call `POST /api/v1/auth/register`, for example:

   ```json
   {
     "full_name": "Gym Owner",
     "email": "owner@example.com",
     "password": "UseYourOwnStrongPassword123!",
     "gym": {"name": "My Gym", "phone": "9876543210"}
   }
   ```

3. With the default file email backend, open the newest file under
   `backend/var/mail/`. Copy its token locally into `POST /auth/verify-email`:
   `{"token": "..."}`. These files contain secrets; do not share them.
4. Call `/auth/login` with the email/password. Copy `access_token` into Swagger's
   **Authorize** dialog (the raw token; Swagger adds `Bearer`).
5. Try `/auth/me`, `/gyms` and `PATCH /gyms/{gym_id}` using the returned gym ID.
6. Refresh using `{"refresh_token": "..."}`. Replace both stored tokens with the
   returned pair. After logout, the old access token must return 401.
7. To reset a password, request `/auth/forgot-password`, read the new local mail,
   and call `/auth/reset-password` with `token` and `new_password`. Log in again.

## Email delivery and local administration

`EMAIL_BACKEND=file` writes `.eml` messages to `backend/var/mail/`, ignored by Git.
It does not send real email. A transactional MySQL outbox stores encrypted mail
payloads and retries failed deliveries without losing the registered account.
Payloads are erased from the outbox after delivery. The file backend uses a
stable filename per message; SMTP delivery is at-least-once if a process crashes
after sending but before recording success.

For real delivery, configure `EMAIL_BACKEND=smtp`, `EMAIL_FROM`, `SMTP_HOST`,
`SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` and `SMTP_STARTTLS=true`. SMTP uses
STARTTLS with certificate verification. Production settings require SMTP/TLS.
SMTP credentials and actual external delivery have not been configured by this
implementation. Retry pending mail explicitly with:

```powershell
python -m app.cli deliver-mail
```

For production, schedule this command periodically for failed delivery retries.
Do not rotate `JWT_SECRET` without planning for invalid JWTs and pending outbox
payloads encrypted with the old key.

Create the first platform admin explicitly from the local terminal:

```powershell
python -m app.cli create-admin --email admin@example.com --name "Platform Admin"
```

The command prompts for a password, creates a trusted verified admin, records an
audit event and refuses to overwrite/elevate an existing account. No admin is
seeded automatically. Gym owners cannot create platform admins through the API.

Use HTTPS when deploying. Configure trusted proxy addresses explicitly before
using forwarded client IPs for rate limiting; for direct local testing you can
run Uvicorn with `--no-proxy-headers`.

## Migrations

Phase 2 Part 1 adds the gym membership plan catalogue. Migration `0003` creates
`membership_plans`; apply it with `python -m alembic upgrade head`.

## Membership plans (Phase 2, Part 1)

| Method and path (under `/api/v1`) | Access |
| --- | --- |
| `GET /gyms/{gym_id}/plans` | Verified active gym members |
| `GET /gyms/{gym_id}/plans/{plan_id}` | Verified active gym members |
| `POST /gyms/{gym_id}/plans` | Gym owner |
| `PATCH /gyms/{gym_id}/plans/{plan_id}` | Gym owner |

All four routes require an active gym and active membership. Platform admin
status does not bypass gym membership/owner checks. Every plan lookup includes
the gym ID, including when the user owns multiple gyms.

Create example:

```json
{
  "name": "Monthly Fitness",
  "description": "Gym floor access",
  "price": "1500.00",
  "duration_value": 1,
  "duration_unit": "months",
  "is_active": true
}
```

Pricing is fixed to INR for this release. Prices use SQL DECIMAL(10,2) and JSON
decimal strings: range 0–99,999,999.99, with at most two fractional digits.
Plan names must be nonblank, at most 100 characters and unique within a gym
(case-insensitive). Description is optional, up to 2,000 characters.

Monthly/quarterly/half-yearly/yearly presets represent 1/3/6/12 calendar months.
Custom durations support 1–120 calendar months or 1–3,650 fixed days. Calendar
months are not converted to 30 days. Actual membership assignment and expiry
calculation belong to Phase 2 Part 3, which must snapshot the agreed plan price
and duration. This module does not create membership or payment records.

List accepts `q` (literal case-insensitive name search), `is_active`, `offset`
and `limit` (1–100; default 20), returning `{items, total, offset, limit}`.
Results sort active plans first, then newest ID first. Authorized nonowners can
read both active and inactive plans. Status filtering is explicit.

PATCH accepts the fields above except currency. Only supplied fields change;
`description: null` clears the description. Required fields cannot be null,
empty updates are rejected, and the final combined duration is validated.
Use `{"is_active": false}` to deactivate and `{"is_active": true}` to reactivate.
There is no delete API. Duplicate names return 409; invalid data returns 422;
missing or other-gym plan IDs return 404. Writes create audit events in the same
transaction; failed writes roll back their audit entries too.

The frontend sidebar's **Membership plans** page uses the selected gym. It
provides create/edit dialogs, duration presets/custom input, exact-price forms,
search, status filters, pagination and confirmation before status changes. It
shows read-only plans to other roles and blocks inactive/suspended gym access.

## Migration workflow

The committed `0001` migration creates `users`, `gyms`, `gym_users` and Alembic's
version table when applied to a fresh database. Migration `0002` adds
`auth_sessions`, `refresh_tokens`, `action_tokens`, `audit_logs`, `email_outbox`
and `rate_limit_buckets`. Use migrations instead of `Base.metadata.create_all()`.

After future model changes:

```powershell
python -m alembic revision --autogenerate -m "describe the schema change"
# Review the generated migration before applying it.
python -m alembic upgrade head
python -m alembic check
```

MySQL DDL is not transactional. Review migrations before applying them; the
initial downgrade drops these tables and their data. Do not downgrade a populated
database without planning for data preservation.

## Verification

### Correctness and recovery notes

- Collections and outstanding dues count only `paid` / `partial` payments.
  Pending or refunded records never reduce a balance. Expired and cancelled
  memberships retain unpaid balances; their display status is date-aware.
- Phone updates and switches between permitted staff roles preserve member
  assignments. Explicit deactivation and removal clear assignments.
- Manual and automatic attendance checkout both lock the member first, then
  re-read and lock the attendance row. Automatic checkout preserves a manual
  checkout that committed after its initial scan and records an audit event.
- `DB_TIMEZONE_OFFSET` defaults to `+05:30`, matching this project's existing
  SQL-generated DATETIME metadata. SQL sessions explicitly use that offset.
  Dashboard payment/member activity timestamps are converted from this clock
  to UTC before sorting; attendance timestamps are already UTC. Existing stored
  dates are not rewritten. Keep this setting aligned with the existing data;
  changing it on a populated database requires a separate conversion plan.
- To revoke the removed shared default staff password and existing sessions,
  use `python -m app.cli secure-legacy-staff --apply`. Without `--apply`, the
  command only counts matching accounts. It is repeatable and sends no email.
  Affected staff appear as setup pending; an owner can use **Resend invitation**,
  then staff can set a personal password at `/accept-invitation`.

### Platform administration

Verified, active platform administrators can use these read-only endpoints:

| Endpoint (under `/api/v1`) | Result |
| --- | --- |
| `GET /admin/overview` | Global total, active, inactive and suspended gym counts |
| `GET /admin/gyms/{gym_id}` | Gym details and all assigned owners, including inactive owner memberships |
| `GET /admin/gyms/{gym_id}/plans` | Paginated plan catalog; filters `q`, `is_active`, `offset`, `limit` |
| `GET /admin/audit-logs` | Paginated events; filters `gym_id`, `actor_id`, literal event substring `event`, inclusive UTC dates `date_from` / `date_to`, `offset`, `limit` |

Plans and audit results return `{items, total, offset, limit}`. Page limits are
1–100, default 20. Audit sorting is timestamp descending, then ID descending.
Invalid date ranges return 422. Missing gyms return 404. Audit timestamps include
UTC timezone information; actor/gym names are current values and may be absent.
Historical before/after field values were not recorded and are not synthesized.

Admin reads include inactive/suspended gyms without requiring gym membership.
These endpoints expose no plan mutations and do not bypass owner permissions on
the existing gym endpoints. Password hashes, tokens and email payloads are never
included in these responses. Existing gym status changes still record audit events.
No schema migration is needed for these admin views.

Frontend: administrators land on `/admin` with live counts and the gym directory.
Click a gym name for `/admin/gyms/:id` (owners and read-only plans), or open
`/admin/audit` from the sidebar. A gym detail link prefilters history for that gym.
Counts reload after status updates. All admin pages enforce the platform role;
the backend enforces it independently. Empty, loading, error and retry states
are provided for each data view.

```powershell
python -m pip check
python -m unittest discover -s tests -v
```

The default suite runs health/security checks and skips MySQL integration checks.
The integration suite covers schema constraints, registration rollback, login,
verification/reset, refresh/replay/logout, tenant and role restrictions, rate
limits, audit events and retryable email delivery. Email is mocked during API
tests, so no real messages are sent. Run after migrations:

```powershell
$env:RUN_MYSQL_TESTS = "1"
try {
    python -m unittest discover -s tests -v
} finally {
    Remove-Item Env:RUN_MYSQL_TESTS
}
python -m alembic check
```

Database tests use transactions and savepoints, roll back all test rows and never
drop or recreate tables. MySQL auto-increment counters can still advance.
