from pathlib import Path
from typing import Literal

from pydantic import Field, SecretStr, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    DB_HOST: str = Field(min_length=1)
    DB_PORT: int = Field(default=3306, ge=1, le=65535)
    DB_NAME: str = Field(min_length=1)
    DB_USER: str = Field(min_length=1)
    DB_PASSWORD: SecretStr
    # Existing server-generated DATETIME metadata is stored in India time.
    # Pin the SQL session clock so server/deployment timezone changes cannot
    # silently change the meaning of new metadata rows.
    DB_TIMEZONE_OFFSET: str = Field(default="+05:30", pattern=r"^[+-](?:0[0-9]|1[0-3]):[0-5][0-9]$")
    JWT_SECRET: SecretStr = Field(min_length=32)
    JWT_ISSUER: str = "gym-saas"
    JWT_AUDIENCE: str = "gym-saas-api"
    ACCESS_TOKEN_MINUTES: int = Field(default=15, ge=1, le=60)
    REFRESH_TOKEN_DAYS: int = Field(default=30, ge=1, le=90)
    VERIFY_TOKEN_MINUTES: int = Field(default=1440, ge=1, le=2880)
    RESET_TOKEN_MINUTES: int = Field(default=30, ge=1, le=60)
    AUTH_RATE_LIMIT: int = Field(default=30, ge=1)
    ACCOUNT_RATE_LIMIT: int = Field(default=10, ge=1)
    RATE_LIMIT_SECONDS: int = Field(default=60, ge=1)
    APP_ENV: Literal["development", "production"] = "development"
    EMAIL_BACKEND: Literal["file", "smtp"] = "file"
    EMAIL_FROM: str = "no-reply@gym-saas.local"
    SMTP_HOST: str = ""
    SMTP_PORT: int = Field(default=587, ge=1, le=65535)
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: SecretStr = SecretStr("")
    SMTP_STARTTLS: bool = True
    BUSINESS_TIMEZONE: str = "Asia/Kolkata"

    @model_validator(mode="after")
    def validate_email_backend(self):
        from zoneinfo import ZoneInfo
        ZoneInfo(self.BUSINESS_TIMEZONE)
        if self.APP_ENV == "production" and self.EMAIL_BACKEND != "smtp":
            raise ValueError("Production requires the SMTP email backend")
        if self.EMAIL_BACKEND == "smtp" and not self.SMTP_HOST:
            raise ValueError("SMTP_HOST is required for SMTP delivery")
        if self.APP_ENV == "production" and not self.SMTP_STARTTLS:
            raise ValueError("Production SMTP requires TLS")
        return self

    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
        hide_input_in_errors=True,
    )


settings = Settings()
