import uuid

from app.config import settings

_EXTENSION_BY_MIME_TYPE = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
}


class InvalidAttachmentError(Exception):
    """Raised when an attachment fails validation (type, size, or count)."""


def validate_attachment(*, mime_type: str, file_size_bytes: int, existing_attachment_count: int) -> None:
    """Validate an attachment's declared metadata before it's persisted.

    NOTE: this is a metadata skeleton, not a real upload pipeline — no
    object storage (S3/R2/Azure Blob/...) is wired up in this project yet.
    Callers are expected to have already validated the *actual* file
    against these same rules server-side once real upload infrastructure
    exists; trusting client-declared `mime_type`/`file_size_bytes` alone is
    not safe for production and must not be treated as such.
    """
    if existing_attachment_count >= settings.max_attachments_per_job:
        raise InvalidAttachmentError(
            f"A job can have at most {settings.max_attachments_per_job} attachments"
        )
    if mime_type not in settings.allowed_attachment_mime_types_list:
        raise InvalidAttachmentError(f"Unsupported file type: {mime_type}")
    if file_size_bytes <= 0 or file_size_bytes > settings.max_attachment_size_bytes:
        raise InvalidAttachmentError(
            f"File size must be between 1 and {settings.max_attachment_size_bytes} bytes"
        )


def build_storage_key(*, job_id: int, mime_type: str) -> str:
    """A generated, opaque storage path — never derived from the client-
    supplied original file name, which is untrusted input."""
    extension = _EXTENSION_BY_MIME_TYPE.get(mime_type, "bin")
    return f"job_attachments/{job_id}/{uuid.uuid4().hex}.{extension}"
