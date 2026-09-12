"""Object storage for job attachments.

Cloudflare R2 by default (S3-compatible API, no egress fees — see
app/config.py's rationale), but any S3-compatible endpoint works, including
real AWS S3 (leave OBJECT_STORAGE_ENDPOINT_URL unset and use a real AWS
region). Callers never talk to boto3 directly — they go through
upload_object()/public_url() here so the bucket can be swapped without
touching app/main.py or app/services/job_attachment_service.py.
"""

from __future__ import annotations

from functools import lru_cache
from typing import BinaryIO

import boto3
from botocore.client import Config as BotoConfig
from botocore.exceptions import BotoCoreError, ClientError

from app.config import settings


class StorageNotConfiguredError(Exception):
    """Object storage credentials/bucket aren't set (HTTP 503 at the route)."""


class StorageUploadError(Exception):
    """The upload itself failed against the configured bucket (HTTP 502)."""


@lru_cache(maxsize=1)
def _client():
    if not settings.object_storage_configured:
        raise StorageNotConfiguredError(
            "Object storage is not configured — set OBJECT_STORAGE_BUCKET, "
            "OBJECT_STORAGE_ACCESS_KEY_ID, OBJECT_STORAGE_SECRET_ACCESS_KEY "
            "and OBJECT_STORAGE_PUBLIC_BASE_URL before uploading attachments."
        )
    return boto3.client(
        "s3",
        endpoint_url=settings.object_storage_endpoint_url or None,
        region_name=settings.object_storage_region,
        aws_access_key_id=settings.object_storage_access_key_id,
        aws_secret_access_key=settings.object_storage_secret_access_key,
        config=BotoConfig(
            signature_version="s3v4",
            connect_timeout=settings.object_storage_upload_timeout_seconds,
            read_timeout=settings.object_storage_upload_timeout_seconds,
        ),
    )


def clear_client_cache() -> None:
    """Test-only: drop the cached boto3 client so a test can point it at a
    freshly mocked bucket/endpoint."""
    _client.cache_clear()


def upload_object(*, storage_key: str, content: bytes | BinaryIO, content_type: str) -> None:
    try:
        _client().put_object(
            Bucket=settings.object_storage_bucket,
            Key=storage_key,
            Body=content,
            ContentType=content_type,
        )
    except (BotoCoreError, ClientError) as exc:
        raise StorageUploadError(f"Failed to upload {storage_key!r} to object storage") from exc


def public_url(storage_key: str) -> str:
    base = settings.object_storage_public_base_url.rstrip("/")
    return f"{base}/{storage_key}"
