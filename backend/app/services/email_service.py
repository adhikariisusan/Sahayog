"""Outbound email via plain SMTP — stdlib only, no provider SDK, so any
SMTP-capable provider (Gmail for local dev, SendGrid/SES/Mailgun's SMTP
relay for production) works through the same few Settings fields with no
new dependency. Mirrors geocoding_service.py's external-wrapper shape: a
NotConfigured error is distinct from the send itself failing.
"""

import smtplib
from email.mime.text import MIMEText

from app.config import settings


class EmailNotConfiguredError(Exception):
    """SMTP isn't set up (HTTP 503 at the route)."""


class EmailSendError(Exception):
    """SMTP is configured but the send itself failed (HTTP 502)."""


def require_configured() -> None:
    if not settings.email_configured:
        raise EmailNotConfiguredError(
            "Email isn't configured — set SMTP_HOST and SMTP_FROM_ADDRESS before requesting a reset."
        )


def send_password_reset_email(to_email: str, code: str) -> None:
    require_configured()

    message = MIMEText(
        f"Your Sahayog password reset code is {code}. It expires in 15 minutes.\n\n"
        "If you didn't ask to reset your password, you can safely ignore this email."
    )
    message["Subject"] = "Your Sahayog password reset code"
    message["From"] = settings.smtp_from_address
    message["To"] = to_email

    try:
        with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=10) as server:
            server.starttls()
            if settings.smtp_username:
                server.login(settings.smtp_username, settings.smtp_password)
            server.send_message(message)
    except (smtplib.SMTPException, OSError) as exc:
        raise EmailSendError("Unable to send the reset email right now. Please try again.") from exc
