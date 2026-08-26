from unittest.mock import patch

from app.config import settings


def _create_job(client, headers):
    return client.post(
        "/jobs",
        json={"title": "Leaking pipe", "description": "Under the sink", "category_id": 1, "offered_amount": "1500.00"},
        headers=headers,
    ).json()


def _attachment_payload(**overrides):
    payload = {
        "storage_key": "job_attachments/1/abc123.jpg",
        "original_file_name": "leak.jpg",
        "mime_type": "image/jpeg",
        "file_size_bytes": 1024,
    }
    payload.update(overrides)
    return payload


class TestCreateAttachment:
    def test_valid_image_is_accepted(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = client.post(
            f"/jobs/{job['id']}/attachments", json=_attachment_payload(), headers=headers
        )

        assert response.status_code == 201
        body = response.json()
        assert body["job_id"] == job["id"]
        assert body["mime_type"] == "image/jpeg"

    def test_unsupported_mime_type_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = client.post(
            f"/jobs/{job['id']}/attachments",
            json=_attachment_payload(mime_type="application/pdf"),
            headers=headers,
        )

        assert response.status_code == 400

    def test_oversized_file_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = client.post(
            f"/jobs/{job['id']}/attachments",
            json=_attachment_payload(file_size_bytes=settings.max_attachment_size_bytes + 1),
            headers=headers,
        )

        assert response.status_code == 400

    def test_zero_byte_file_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = client.post(
            f"/jobs/{job['id']}/attachments",
            json=_attachment_payload(file_size_bytes=0),
            headers=headers,
        )

        assert response.status_code == 422

    def test_exceeding_the_per_job_attachment_limit_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)
        with patch.object(settings, "max_attachments_per_job", 2):
            for i in range(2):
                response = client.post(
                    f"/jobs/{job['id']}/attachments",
                    json=_attachment_payload(storage_key=f"job_attachments/1/{i}.jpg"),
                    headers=headers,
                )
                assert response.status_code == 201

            response = client.post(
                f"/jobs/{job['id']}/attachments",
                json=_attachment_payload(storage_key="job_attachments/1/overflow.jpg"),
                headers=headers,
            )

        assert response.status_code == 400

    def test_only_the_jobs_client_can_attach_images(self, client, register) -> None:
        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        job = _create_job(client, owner_headers)

        response = client.post(
            f"/jobs/{job['id']}/attachments", json=_attachment_payload(), headers=other_headers
        )

        assert response.status_code == 403

    def test_attachments_require_authentication(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job = _create_job(client, headers)

        response = client.post(f"/jobs/{job['id']}/attachments", json=_attachment_payload())

        assert response.status_code == 401

    def test_attachment_on_nonexistent_job_is_404(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post("/jobs/999999/attachments", json=_attachment_payload(), headers=headers)

        assert response.status_code == 404


class TestListAttachments:
    def test_lists_only_attachments_for_the_requested_job(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        job_a = _create_job(client, headers)
        job_b = _create_job(client, headers)
        client.post(
            f"/jobs/{job_a['id']}/attachments",
            json=_attachment_payload(storage_key="job_attachments/a/1.jpg"),
            headers=headers,
        )
        client.post(
            f"/jobs/{job_b['id']}/attachments",
            json=_attachment_payload(storage_key="job_attachments/b/1.jpg"),
            headers=headers,
        )

        response = client.get(f"/jobs/{job_a['id']}/attachments", headers=headers)

        body = response.json()
        assert len(body) == 1
        assert body[0]["job_id"] == job_a["id"]

    def test_a_provider_can_view_attachments_before_bidding(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_job(client, client_headers)
        client.post(f"/jobs/{job['id']}/attachments", json=_attachment_payload(), headers=client_headers)

        response = client.get(f"/jobs/{job['id']}/attachments", headers=provider_headers)

        assert response.status_code == 200
        assert len(response.json()) == 1
