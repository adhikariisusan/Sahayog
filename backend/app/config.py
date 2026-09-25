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

    # Job attachment limits, enforced by app/services/job_attachment_service.py
    # regardless of whether object storage below is configured.
    max_attachments_per_job: int = 6
    max_attachment_size_bytes: int = 8 * 1024 * 1024
    allowed_attachment_mime_types: str = "image/jpeg,image/png,image/webp"

    # Object storage (Cloudflare R2 by default — S3-compatible API, zero
    # egress fees, matches the cost-minimization approach used elsewhere in
    # this project). Point at real AWS S3 instead by clearing
    # OBJECT_STORAGE_ENDPOINT_URL and setting OBJECT_STORAGE_REGION to a real
    # AWS region. See app/services/storage_service.py.
    object_storage_endpoint_url: str = ""
    object_storage_region: str = "auto"
    object_storage_bucket: str = ""
    object_storage_access_key_id: str = ""
    object_storage_secret_access_key: str = ""
    # Public base URL attachments are served from (an R2 public bucket URL,
    # a custom domain fronting the bucket, or an S3 static-site/CloudFront
    # URL). No trailing slash.
    object_storage_public_base_url: str = ""
    object_storage_upload_timeout_seconds: int = 10

    # Geoapify — autocomplete/reverse-geocoding proxy (app/services/geocoding_service.py).
    # This key is used server-side only; it is never sent to the mobile
    # client. The mobile app's own map-tile key is a separate concern,
    # supplied to the Flutter build via --dart-define, not through here.
    geoapify_api_key: str = ""
    geoapify_request_timeout_seconds: int = 8

    # Google Sign-In. This is the *Web* OAuth client ID Firebase created
    # automatically when Google sign-in was enabled in the Firebase console
    # (Authentication → Sign-in method → Google → Web SDK configuration) —
    # not the Android/iOS client IDs. Mobile passes this as `serverClientId`
    # to the google_sign_in package so the ID token it gets back carries
    # this ID as its `aud` claim, which is what verify_id_token below checks.
    google_web_client_id: str = ""

    @property
    def google_signin_configured(self) -> bool:
        return bool(self.google_web_client_id)

    # Outbound email (password reset codes) — plain SMTP rather than a
    # provider SDK, so any SMTP-capable provider (Gmail for local dev,
    # SendGrid/SES/Mailgun's SMTP relay for production) works through the
    # same few settings, no new dependency. See app/services/email_service.py.
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_username: str = ""
    smtp_password: str = ""
    smtp_from_address: str = ""

    @property
    def email_configured(self) -> bool:
        return bool(self.smtp_host and self.smtp_from_address)

    # Push notifications (Firebase Cloud Messaging) — the full service
    # account JSON as one line, downloaded from the same "Sahayog" Firebase
    # project already used for Google Sign-In (Project settings → Service
    # accounts → Generate new private key). See app/services/push_service.py.
    firebase_service_account_json: str = ""

    @property
    def push_configured(self) -> bool:
        return bool(self.firebase_service_account_json)

    @property
    def allowed_attachment_mime_types_list(self) -> list[str]:
        return [t.strip() for t in self.allowed_attachment_mime_types.split(",") if t.strip()]

    @property
    def object_storage_configured(self) -> bool:
        return bool(
            self.object_storage_bucket
            and self.object_storage_access_key_id
            and self.object_storage_secret_access_key
            and self.object_storage_public_base_url
        )

    @property
    def geoapify_configured(self) -> bool:
        return bool(self.geoapify_api_key)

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
