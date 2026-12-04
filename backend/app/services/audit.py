from sqlalchemy.orm import Session

from app.models import AuditLog


def audit(db: Session, event: str, actor_id: int | None = None, gym_id: int | None = None):
    """Record identifiers and event names only; never credentials or payloads."""
    db.add(AuditLog(event=event, actor_id=actor_id, gym_id=gym_id))
