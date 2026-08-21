from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = (
        "postgresql+psycopg://sahayog:sahayog@localhost:5432/sahayog"
    )

    # ponytail: dev-only default secret, override via .env before any real
    # deployment. Upgrade path: required env var with no fallback.
    jwt_secret_key: str = "dev-secret-change-me-before-any-real-deployment"
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 60 * 24


settings = Settings()
