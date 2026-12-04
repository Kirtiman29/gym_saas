from datetime import datetime, timezone
from pydantic import BaseModel, field_validator


class UTCModel(BaseModel):
    @field_validator('*', mode='after', check_fields=False)
    @classmethod
    def utc_datetimes(cls, value, info):
        # Only application-written timestamps are UTC. DB-generated metadata
        # retains its existing representation until a dedicated data migration.
        if info.field_name in {'check_in_time', 'check_out_time', 'last_visit_at', 'timestamp'} and isinstance(value, datetime) and value.tzinfo is None:
            return value.replace(tzinfo=timezone.utc)
        return value
