from unittest.mock import patch

from app.config import settings


def _create_job(client, headers):
    return client.post(
        "/jobs",
        json={"title": "Leaking pipe", "description": "Under the sink", "category_id": 1, "offered_amount": "1500.00"},
        headers=headers,
    ).json()


def _upload(client, job_id, headers, *, content: bytes = b"fake-jpeg-bytes", filename="leak.jpg", mime_type="image/jpeg"):
    return client.post(
        f"/jobs/{job_id}/attachments",
        files={"file": (filename, content, mime_type)},
        headers=headers,
    )


class TestCreateAttachment:
    def test_valid_image_is_uploaded_and_recorded(self, client, register, s3_bucket) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = _upload(client, job["id"], headers)

        assert response.status_code == 201
        body = response.json()
        assert body["job_id"] == job["id"]
        assert body["mime_type"] == "image/jpeg"
        assert body["original_file_name"] == "leak.jpg"
        assert body["file_size_bytes"] == len(b"fake-jpeg-bytes")
        assert body["url"] == f"https://test-attachments.example.com/{body['storage_key']}"

        # The bytes actually landed in the bucket under the generated key.
        stored = s3_bucket.get_object(Bucket="sahayog-test-attachments", Key=body["storage_key"])
        assert stored["Body"].read() == b"fake-jpeg-bytes"

    def test_storage_key_is_server_generated_not_client_supplied(self, client, register, s3_bucket) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = _upload(client, job["id"], headers, filename="../../etc/passwd.jpg")

        assert response.status_code == 201
        storage_key = response.json()["storage_key"]
        assert storage_key.startswith(f"job_attachments/{job['id']}/")
        assert ".." not in storage_key

    def test_unsupported_mime_type_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = _upload(client, job["id"], headers, mime_type="application/pdf")

        assert response.status_code == 400

    def test_oversized_file_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        with patch.object(settings, "max_attachment_size_bytes", 10):
            response = _upload(client, job["id"], headers, content=b"x" * 11)

        assert response.status_code == 400

    def test_zero_byte_file_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = _upload(client, job["id"], headers, content=b"")

        assert response.status_code == 400

    def test_exceeding_the_per_job_attachment_limit_is_rejected(self, client, register, s3_bucket) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)
        with patch.object(settings, "max_attachments_per_job", 2):
            for i in range(2):
                response = _upload(client, job["id"], headers, filename=f"{i}.jpg")
                assert response.status_code == 201

            response = _upload(client, job["id"], headers, filename="overflow.jpg")

        assert response.status_code == 400

    def test_only_the_jobs_client_can_attach_images(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        job = _create_job(client, owner_headers)

        response = _upload(client, job["id"], other_headers)

        assert response.status_code == 403

    def test_attachments_require_authentication(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = client.post(f"/jobs/{job['id']}/attachments", files={"file": ("leak.jpg", b"x", "image/jpeg")})

        assert response.status_code == 401

    def test_attachment_on_nonexistent_job_is_404(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _upload(client, 999999, headers)

        assert response.status_code == 404

    def test_upload_without_storage_configured_returns_503(self, client, register) -> None:
        """No s3_bucket fixture here — object storage is left unconfigured,
        matching a real environment that hasn't set the OBJECT_STORAGE_*
        env vars yet (see .env.example)."""
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = _upload(client, job["id"], headers)

        assert response.status_code == 503


class TestListAttachments:
    def test_lists_only_attachments_for_the_requested_job(self, client, register, s3_bucket) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_a = _create_job(client, headers)
        job_b = _create_job(client, headers)
        _upload(client, job_a["id"], headers, filename="a.jpg")
        _upload(client, job_b["id"], headers, filename="b.jpg")

        response = client.get(f"/jobs/{job_a['id']}/attachments", headers=headers)

        body = response.json()
        assert len(body) == 1
        assert body[0]["job_id"] == job_a["id"]

    def test_a_provider_can_view_attachments_before_bidding(self, client, register, s3_bucket) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_job(client, client_headers)
        _upload(client, job["id"], client_headers)

        response = client.get(f"/jobs/{job['id']}/attachments", headers=provider_headers)

        assert response.status_code == 200
        assert len(response.json()) == 1
