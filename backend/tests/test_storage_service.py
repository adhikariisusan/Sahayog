from unittest.mock import patch

import pytest

from app.config import settings
from app.services import storage_service


class TestPublicUrl:
    def test_joins_base_url_and_key(self) -> None:
        with patch.object(settings, "object_storage_public_base_url", "https://cdn.example.com"):
            assert (
                storage_service.public_url("job_attachments/1/a.jpg")
                == "https://cdn.example.com/job_attachments/1/a.jpg"
            )

    def test_strips_a_trailing_slash_on_the_base_url(self) -> None:
        with patch.object(settings, "object_storage_public_base_url", "https://cdn.example.com/"):
            assert (
                storage_service.public_url("job_attachments/1/a.jpg")
                == "https://cdn.example.com/job_attachments/1/a.jpg"
            )


class TestUploadWithoutConfiguration:
    def test_raises_storage_not_configured(self) -> None:
        storage_service.clear_client_cache()
        with (
            patch.object(settings, "object_storage_bucket", ""),
            patch.object(settings, "object_storage_access_key_id", ""),
            patch.object(settings, "object_storage_secret_access_key", ""),
            patch.object(settings, "object_storage_public_base_url", ""),
        ):
            with pytest.raises(storage_service.StorageNotConfiguredError):
                storage_service.upload_object(
                    storage_key="job_attachments/1/a.jpg", content=b"x", content_type="image/jpeg"
                )
        storage_service.clear_client_cache()


class TestUploadWithMockedBucket:
    def test_uploads_bytes_retrievable_at_the_same_key(self, s3_bucket) -> None:
        storage_service.upload_object(
            storage_key="job_attachments/1/a.jpg", content=b"hello", content_type="image/jpeg"
        )

        stored = s3_bucket.get_object(Bucket=settings.object_storage_bucket, Key="job_attachments/1/a.jpg")
        assert stored["Body"].read() == b"hello"
        assert stored["ContentType"] == "image/jpeg"
