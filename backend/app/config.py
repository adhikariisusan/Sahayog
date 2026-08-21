from typing import Literal

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# Enforced below: Settings refuses to construct if this is still in use
# while ENVIRONMENT=production.
DEV_JWT_SECRET_KEY = "dev-secret-change-me-before-any-real-deployment"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    environment: Literal["development", "production"] = "development"

    database_url: str = (
        "postgresql+psycopg://sahayog:sahayog@localhost:5432/sahayog"
    )

    jwt_secret_key: str = DEV_JWT_SECRET_KEY
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 60 * 24

    # Comma-separated list of allowed browser origins, e.g. "https://app.example.com".
    # Not needed for native/mobile clients, only for Flutter web (flutter run -d chrome).
    cors_allowed_origins: str = ""

    @property
    def cors_allowed_origins_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_allowed_origins.split(",") if origin.strip()]

    @model_validator(mode="after")
    def _reject_dev_jwt_secret_in_production(self) -> "Settings":
        if self.environment == "production" and self.jwt_secret_key == DEV_JWT_SECRET_KEY:
            raise ValueError(
                "JWT_SECRET_KEY is still the development default while "
                "ENVIRONMENT=production. Set a real secret via the "
                "JWT_SECRET_KEY environment variable before starting."
            )
        return self


settings = Settings()
