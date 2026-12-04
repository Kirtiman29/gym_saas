"""Explicit local administration; never expose admin creation over public HTTP."""

import argparse
from getpass import getpass

from pydantic import TypeAdapter, EmailStr
from sqlalchemy import select

from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models import User
from app.services.audit import audit
from app.services.mail import deliver_pending


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    admin = commands.add_parser("create-admin", help="Create a new trusted, verified platform admin")
    admin.add_argument("--email", required=True)
    admin.add_argument("--name", required=True)
    commands.add_parser("deliver-mail", help="Retry pending email deliveries (up to 100)")
    repair = commands.add_parser("secure-legacy-staff", help="Invalidate the removed shared default password; sends no mail")
    repair.add_argument("--apply", action="store_true", help="Apply credential/session repair; otherwise count only")
    args = parser.parse_args()
    with SessionLocal() as db:
        if args.command == "secure-legacy-staff":
            from app.services.legacy_staff import secure_legacy_staff
            count = secure_legacy_staff(db, args.apply)
            print(f"Legacy staff accounts {'secured' if args.apply else 'found'}: {count}. No email sent.")
            return
        if args.command == "deliver-mail":
            print(f"Delivered {deliver_pending(db)} pending messages.")
            return
        email = str(TypeAdapter(EmailStr).validate_python(args.email)).lower()
        if len(email) > 254 or not 1 <= len(args.name.strip()) <= 100:
            parser.error("Invalid email or name length")
        if db.scalar(select(User.id).where(User.email == email)):
            parser.error("Account already exists; this command does not elevate existing accounts")
        password = getpass("New admin password (12-128 characters): ")
        if not 12 <= len(password) <= 128:
            parser.error("Password must contain 12-128 characters")
        if getpass("Confirm password: ") != password:
            parser.error("Passwords do not match")
        user = User(
            email=email, full_name=args.name.strip(), hashed_password=hash_password(password),
            is_platform_admin=True, is_email_verified=True,
        )
        db.add(user)
        db.flush()
        audit(db, "admin.created_locally", user.id)
        db.commit()
        print("Platform admin created. Log in using /api/v1/auth/login.")


if __name__ == "__main__":
    main()
