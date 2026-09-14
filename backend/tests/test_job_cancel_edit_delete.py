"""Three ways a client can back out of or change their own job: delete a
draft that was never posted, edit one that's still open for offers, or
cancel one at any point before the work is actually done."""


def _draft_job(client, headers, **overrides):
    payload = {
        "title": "Fix leaking sink",
        "description": "Kitchen tap",
        "category_id": 1,
        "offered_amount": "1000.00",
        "publish": False,
    }
    payload.update(overrides)
    return client.post("/jobs", json=payload, headers=headers).json()


def _published_job(client, headers, **overrides):
    payload = {
        "title": "Fix leaking sink",
        "description": "Kitchen tap",
        "category_id": 1,
        "offered_amount": "1000.00",
    }
    payload.update(overrides)
    return client.post("/jobs", json=payload, headers=headers).json()


def _accepted_job(client, client_headers, provider_headers, amount="1000.00"):
    job = _published_job(client, client_headers, offered_amount=amount)
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestDeleteJob:
    def test_deleting_a_draft_succeeds(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _draft_job(client, client_headers)

        response = client.delete(f"/jobs/{job['id']}", headers=client_headers)

        assert response.status_code == 204
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).status_code == 404

    def test_deleting_removes_its_attachments_too(self, client, register, s3_bucket) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _draft_job(client, client_headers)
        upload = client.post(
            f"/jobs/{job['id']}/attachments",
            files={"file": ("leak.jpg", b"fake-jpeg-bytes", "image/jpeg")},
            headers=client_headers,
        )
        assert upload.status_code == 201

        response = client.delete(f"/jobs/{job['id']}", headers=client_headers)

        assert response.status_code == 204

    def test_deleting_a_published_job_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _published_job(client, client_headers)

        response = client.delete(f"/jobs/{job['id']}", headers=client_headers)

        assert response.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).status_code == 200

    def test_only_the_client_can_delete(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        other_client = register("other@example.com", role="CLIENT")
        job = _draft_job(client, client_headers)

        response = client.delete(f"/jobs/{job['id']}", headers=other_client)

        assert response.status_code == 403

    def test_delete_on_nonexistent_job_is_404(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")

        response = client.delete("/jobs/999999", headers=client_headers)

        assert response.status_code == 404


class TestEditJob:
    def test_client_can_edit_a_draft(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _draft_job(client, client_headers)

        response = client.patch(
            f"/jobs/{job['id']}", json={"title": "Fix leaking sink urgently"}, headers=client_headers
        )

        assert response.status_code == 200
        assert response.json()["title"] == "Fix leaking sink urgently"
        # Untouched fields stay as they were — a partial update.
        assert response.json()["description"] == "Kitchen tap"

    def test_client_can_edit_a_published_job_with_no_bids(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _published_job(client, client_headers)

        response = client.patch(
            f"/jobs/{job['id']}", json={"offered_amount": "1200.00"}, headers=client_headers
        )

        assert response.status_code == 200
        assert response.json()["offered_amount"] == "1200.00"

    def test_editing_with_a_live_bid_notifies_the_bidder(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _published_job(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_headers)

        response = client.patch(
            f"/jobs/{job['id']}", json={"description": "Actually two taps now"}, headers=client_headers
        )

        assert response.status_code == 200
        notifications = client.get("/notifications", headers=provider_headers).json()
        assert any(n["type"] == "JOB_EDITED" for n in notifications)

    def test_editing_with_no_live_bids_sends_no_notification(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/withdraw", headers=provider_headers)

        client.patch(f"/jobs/{job['id']}", json={"description": "Updated"}, headers=client_headers)

        notifications = client.get("/notifications", headers=provider_headers).json()
        assert not any(n["type"] == "JOB_EDITED" for n in notifications)

    def test_cannot_edit_after_a_bid_is_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        response = client.patch(
            f"/jobs/{job['id']}", json={"title": "New title"}, headers=client_headers
        )

        assert response.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["title"] != "New title"

    def test_only_the_client_can_edit(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _published_job(client, client_headers)

        response = client.patch(
            f"/jobs/{job['id']}", json={"title": "Hijacked"}, headers=provider_headers
        )

        assert response.status_code == 403

    def test_editing_to_an_invalid_category_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _published_job(client, client_headers)

        response = client.patch(
            f"/jobs/{job['id']}", json={"category_id": 999999}, headers=client_headers
        )

        assert response.status_code == 400

    def test_edit_on_nonexistent_job_is_404(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")

        response = client.patch("/jobs/999999", json={"title": "x"}, headers=client_headers)

        assert response.status_code == 404


class TestCancelJob:
    def test_cancelling_before_any_bid_needs_no_reason(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = _published_job(client, client_headers)

        response = client.post(f"/jobs/{job['id']}/cancel", headers=client_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "CANCELLED"

    def test_cancelling_rejects_every_pending_bid_and_notifies_each_bidder(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job = _published_job(client, client_headers)
        bid_a = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=provider_a
        ).json()
        bid_b = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "950.00"}, headers=provider_b
        ).json()

        client.post(f"/jobs/{job['id']}/cancel", headers=client_headers)

        bids = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        statuses = {b["id"]: b["status"] for b in bids}
        assert statuses[bid_a["id"]] == "REJECTED"
        assert statuses[bid_b["id"]] == "REJECTED"
        for headers in (provider_a, provider_b):
            notifications = client.get("/notifications", headers=headers).json()
            assert any(n["type"] == "JOB_CANCELLED" for n in notifications)

    def test_cancelling_after_accept_requires_a_reason(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        response = client.post(f"/jobs/{job['id']}/cancel", headers=client_headers)

        assert response.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "ACCEPTED"

    def test_cancelling_after_accept_with_a_reason_succeeds_and_notifies_the_provider(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/cancel",
            json={"reason": "No longer need this done"},
            headers=client_headers,
        )

        assert response.status_code == 200
        body = response.json()
        assert body["status"] == "CANCELLED"
        assert body["cancellation_reason"] == "No longer need this done"
        notifications = client.get("/notifications", headers=provider_headers).json()
        cancelled = [n for n in notifications if n["type"] == "JOB_CANCELLED"]
        assert cancelled
        assert "No longer need this done" in cancelled[0]["body"]

    def test_cancelling_works_while_in_progress_too(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/cancel", json={"reason": "Change of plans"}, headers=client_headers
        )

        assert response.status_code == 200
        assert response.json()["status"] == "CANCELLED"

    def test_cannot_cancel_once_the_work_is_completed(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/cancel", json={"reason": "Too late"}, headers=client_headers
        )

        assert response.status_code == 400
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "COMPLETED"

    def test_only_the_client_can_cancel(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _published_job(client, client_headers)

        response = client.post(f"/jobs/{job['id']}/cancel", headers=provider_headers)

        assert response.status_code == 403

    def test_cancel_on_nonexistent_job_is_404(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")

        response = client.post("/jobs/999999/cancel", headers=client_headers)

        assert response.status_code == 404

    def test_a_cancelled_job_accepts_no_further_actions(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _published_job(client, client_headers)
        client.post(f"/jobs/{job['id']}/cancel", headers=client_headers)

        assert client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "10.00"}, headers=provider_headers
        ).status_code == 400
        assert client.post(
            f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers
        ).status_code == 400
        assert client.patch(
            f"/jobs/{job['id']}", json={"title": "x"}, headers=client_headers
        ).status_code == 400
