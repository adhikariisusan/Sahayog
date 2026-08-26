import hashlib
import hmac
import secrets
from datetime import datetime, timedelta, timezone

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import User, UserRole

_PBKDF2_ITERATIONS = 260_000
_bearer_scheme = HTTPBearer()


def hash_password(password: str) -> str:
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt), _PBKDF2_ITERATIONS)
    return f"{salt}${digest.hex()}"


def verify_password(password: str, hashed_password: str) -> bool:
    salt, _, expected_hex = hashed_password.partition("$")
    if not salt or not expected_hex:
        return False
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt), _PBKDF2_ITERATIONS)
    return hmac.compare_digest(digest.hex(), expected_hex)


def create_access_token(subject: str, role: UserRole) -> str:
    # `role` is a convenience claim for the client (e.g. to gate UI without
    # a round trip). The server never trusts it for authorization — every
    # protected route still checks `current_user.role` loaded fresh from
    # the database in `get_current_user`.
    expires_at = datetime.now(timezone.utc) + timedelta(minutes=settings.access_token_expire_minutes)
    payload = {"sub": subject, "role": role.value, "exp": expires_at}
    return jwt.encode(payload, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)


def decode_access_token(token: str, db: Session) -> User | None:
    """Shared by `get_current_user` (HTTP, via the Bearer header) and the
    WebSocket chat endpoint (which has no header, only a query param) —
    one place decides what makes a token valid. Returns None rather than
    raising, since the two callers need different error handling (an HTTP
    401 vs. closing a WebSocket)."""
    try:
        payload = jwt.decode(token, settings.jwt_secret_key, algorithms=[settings.jwt_algorithm])
    except jwt.InvalidTokenError:
        return None

    email = payload.get("sub")
    if email is None:
        return None

    return db.scalar(select(User).where(User.email == email))


def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(_bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    credentials_error = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    user = decode_access_token(credentials.credentials, db)
    if user is None:
        raise credentials_error
    return user
