"""Forgot-password: an emailed 6-digit code, not a link. No deep-link or
universal-link wiring exists anywhere in this app (unlike Google Sign-In,
which needed real URL-scheme setup) — a typed code is the simplest thing
that works identically on iOS and Android with zero platform config.
"""

import datetime
import secrets

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.models import PasswordResetCode, User
from app.security import hash_password, verify_password
from app.services.email_service import require_configured, send_password_reset_email

_CODE_EXPIRE_MINUTES = 15
_MAX_ATTEMPTS = 5


class PasswordResetNotAllowedError(Exception):
    """The code/email combination isn't valid right now (HTTP 400)."""


def _now() -> datetime.datetime:
    # Naive UTC, matching every other datetime column in this schema
    # (plain `TIMESTAMP`, no timezone) — an aware value here would raise
    # comparing against `expires_at` once it comes back from the database.
    return datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)


def request_reset(db: Session, email: str) -> None:
    """Emails a reset code if, and only if, `email` belongs to a real
    password-based account — otherwise silently does nothing (no such
    account, or a Google-only account with no password to reset), so the
    caller's response can never be used to enumerate registered emails.

    Checks email is configured *before* looking the account up at all, so
    an unconfigured deployment 503s uniformly regardless of whether the
    address is registered — checking only inside the "account exists"
    branch would leak existence through the status code alone.
    """
    require_configured()

    user = db.scalar(select(User).where(User.email == email))
    if user is None or user.hashed_password is None:
        return

    # At most one live code per account — a fresh request replaces
    # whatever was already outstanding rather than leaving both valid.
    db.execute(
        delete(PasswordResetCode).where(
            PasswordResetCode.user_id == user.id, PasswordResetCode.consumed_at.is_(None)
        )
    )

    code = f"{secrets.randbelow(1_000_000):06d}"
    db.add(
        PasswordResetCode(
            user_id=user.id,
            code_hash=hash_password(code),
            expires_at=_now() + datetime.timedelta(minutes=_CODE_EXPIRE_MINUTES),
        )
    )
    db.commit()

    send_password_reset_email(user.email, code)


def confirm_reset(db: Session, email: str, code: str, new_password: str) -> User:
    """Redeems a code, if valid, and sets the new password.

    Raises the same `PasswordResetNotAllowedError` message regardless of
    which specific thing was wrong (no account, no outstanding code,
    expired, exhausted, or a wrong guess) — so a failed attempt can't be
    used to probe whether an email has an account at all.
    """
    generic_error = PasswordResetNotAllowedError("That code is invalid or has expired.")

    user = db.scalar(select(User).where(User.email == email))
    if user is None:
        raise generic_error

    reset_code = db.scalar(
        select(PasswordResetCode)
        .where(PasswordResetCode.user_id == user.id, PasswordResetCode.consumed_at.is_(None))
        .order_by(PasswordResetCode.created_at.desc())
    )
    if reset_code is None or reset_code.attempts >= _MAX_ATTEMPTS or reset_code.expires_at < _now():
        raise generic_error

    if not verify_password(code, reset_code.code_hash):
        reset_code.attempts += 1
        db.commit()
        raise generic_error

    user.hashed_password = hash_password(new_password)
    reset_code.consumed_at = _now()
    db.commit()
    db.refresh(user)
    return user
