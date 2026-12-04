import base64
import hashlib
import json
import logging
import smtplib
import ssl
from email.message import EmailMessage

from cryptography.fernet import Fernet
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import BACKEND_DIR, settings
from app.core.security import utcnow
from app.models import EmailOutbox

logger = logging.getLogger(__name__)


def cipher() -> Fernet:
    key = hashlib.sha256(("mail:" + settings.JWT_SECRET.get_secret_value()).encode()).digest()
    return Fernet(base64.urlsafe_b64encode(key))


def enqueue(db: Session, email: str, purpose: str, token: str) -> EmailOutbox:
    payload = json.dumps({"email": email, "purpose": purpose, "token": token})
    mail = EmailOutbox(encrypted_payload=cipher().encrypt(payload.encode()).decode())
    db.add(mail)
    db.flush()
    return mail


def send_message(message_id: int, payload: dict) -> None:
    purpose = payload["purpose"]
    endpoint = {"verify_email": "verify-email", "staff_setup": "accept-invitation"}.get(purpose, "reset-password")
    message = EmailMessage()
    message["From"] = settings.EMAIL_FROM
    message["To"] = payload["email"]
    message["Subject"] = "Verify your Gym SaaS email" if purpose == "verify_email" else "Reset your Gym SaaS password"
    if purpose == "staff_setup":
        message.replace_header("Subject", "Set up your Gym SaaS staff account")
    message.set_content(
        f"Open /{endpoint} on your Gym SaaS web app and use this single-use token.\n"
        f"API endpoint: POST /api/v1/auth/{endpoint}.\n\n"
        f"Token: {payload['token']}\n\n"
        "If you did not request this, ignore this email. Do not share this token.\n"
    )
    if settings.EMAIL_BACKEND == "file":
        folder = BACKEND_DIR / "var" / "mail"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / f"{message_id}.eml").write_bytes(message.as_bytes())
        return
    with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=10) as smtp:
        smtp.ehlo()
        if settings.SMTP_STARTTLS:
            smtp.starttls(context=ssl.create_default_context())
            smtp.ehlo()
        if settings.SMTP_USERNAME:
            smtp.login(settings.SMTP_USERNAME, settings.SMTP_PASSWORD.get_secret_value())
        smtp.send_message(message)


def deliver_pending(db: Session, ids: list[int] | None = None, limit: int = 100) -> int:
    """Durable retryable outbox. Payloads are erased after successful delivery."""
    query = select(EmailOutbox).where(EmailOutbox.sent_at.is_(None))
    if ids is not None:
        query = query.where(EmailOutbox.id.in_(ids))
    rows = db.scalars(query.order_by(EmailOutbox.id).limit(limit).with_for_update(skip_locked=True)).all()
    delivered = 0
    for row in rows:
        row.attempts += 1
        try:
            payload = json.loads(cipher().decrypt(row.encrypted_payload.encode()))
            send_message(row.id, payload)
        except Exception:
            # Keep encrypted payload for retry. Never log SMTP messages/tokens.
            logger.warning("Email delivery failed for outbox record %s", row.id)
        else:
            row.sent_at = utcnow()
            row.encrypted_payload = ""
            delivered += 1
    db.commit()
    return delivered
