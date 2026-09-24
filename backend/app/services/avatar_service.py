"""Validation and key-generation for a user's profile picture upload.

Deliberately separate from job_attachment_service: an avatar is a single
slot a new upload replaces, not a per-job gallery with a count cap, so the
two never shared much beyond the same mime/size limits.
"""

import uuid

from app.config import settings

_EXTENSION_BY_MIME_TYPE = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
}


class InvalidAvatarError(Exception):
    """Raised when an avatar image fails type/size validation."""


def validate_avatar(*, mime_type: str, file_size_bytes: int) -> None:
    if mime_type not in settings.allowed_attachment_mime_types_list:
        raise InvalidAvatarError(f"Unsupported file type: {mime_type}")
    if file_size_bytes <= 0 or file_size_bytes > settings.max_attachment_size_bytes:
        raise InvalidAvatarError(
            f"File size must be between 1 and {settings.max_attachment_size_bytes} bytes"
        )


def build_avatar_storage_key(*, user_id: int, mime_type: str) -> str:
    """A generated, opaque storage path — never derived from the client-
    supplied original file name, which is untrusted input."""
    extension = _EXTENSION_BY_MIME_TYPE.get(mime_type, "bin")
    return f"avatars/{user_id}/{uuid.uuid4().hex}.{extension}"
