"""Store timestamps in UTC; use the configured business timezone for dates."""
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

from app.core.config import settings


def business_today():
    return datetime.now(timezone.utc).astimezone(ZoneInfo(settings.BUSINESS_TIMEZONE)).date()


def as_utc(value):
    """Application-written naive timestamps already represent UTC."""
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)


def database_timestamp_utc(value):
    """Convert SQL-generated wall-clock DATETIME metadata to aware UTC."""
    if value.tzinfo is not None:
        return value.astimezone(timezone.utc)
    offset = settings.DB_TIMEZONE_OFFSET
    delta = timedelta(hours=int(offset[1:3]), minutes=int(offset[4:6]))
    zone = timezone(delta if offset[0] == '+' else -delta)
    return value.replace(tzinfo=zone).astimezone(timezone.utc)
