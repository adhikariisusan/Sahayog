"""Admin resolution of a DISPUTED job — the only way one ever moves on.
`is_admin` has no signup path; tests flip it directly in the database, the
same mechanism a real deployment uses."""

from sqlalchemy import text


def _make_admin(db_session, email: str) -> None:
    db_session.execute(text("UPDATE users SET is_admin = true WHERE email = :email"), {"email": email})
    db_session.commit()


def _disputed_job(client, client_headers, provider_headers, amount="1000.00"):
    job = client.post(
        "/jobs",
        json={
            "title": "Fix leaking sink",
            "description": "Kitchen tap",
            "category_id": 1,
            "offered_amount": amount,
        },
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
    client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)
    return job


class TestAdminAccessControl:
    def test_a_non_admin_cannot_list_disputed_jobs(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.get("/admin/disputed-jobs", headers=headers)

        assert response.status_code == 403

    def test_a_non_admin_cannot_resolve_a_dispute(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _disputed_job(client, client_headers, provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": "Looks fine"},
            headers=client_headers,
        )

        assert response.status_code == 403
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["status"] == "DISPUTED"

    def test_a_freshly_registered_account_is_not_an_admin_by_default(self, client, register) -> None:
        headers = register("nobody@example.com", role="CLIENT")

        assert client.get("/admin/disputed-jobs", headers=headers).status_code == 403


class TestListDisputedJobs:
    def test_lists_only_jobs_currently_disputed(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = _disputed_job(client, client_headers, provider_headers)
        # An ordinary open job, not disputed, must not show up.
        client.post(
            "/jobs",
            json={"title": "Other", "description": "d", "category_id": 1, "offered_amount": "1.00"},
            headers=client_headers,
        )

        response = client.get("/admin/disputed-jobs", headers=admin_headers)

        assert response.status_code == 200
        ids = [j["id"] for j in response.json()]
        assert ids == [job["id"]]


class TestResolveDispute:
    def test_close_forces_the_job_closed(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = _disputed_job(client, client_headers, provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": "Evidence supports the provider"},
            headers=admin_headers,
        )

        assert response.status_code == 200
        body = response.json()
        assert body["status"] == "CLOSED"
        assert body["dispute_resolution"] == "CLOSE"
        assert body["dispute_resolution_note"] == "Evidence supports the provider"
        assert body["dispute_resolved_at"] is not None

    def test_close_does_not_require_either_side_to_have_confirmed(self, client, register, db_session) -> None:
        """The whole point of an admin override: the normal both-sides-agree
        gate is exactly what a dispute means broke down."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = _disputed_job(client, client_headers, provider_headers)
        # Payment visibility is scoped to the job's own client/provider, not
        # an admin who isn't a party to it.
        assert client.get(f"/jobs/{job['id']}/payment", headers=client_headers).status_code == 404

        response = client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": "Settled by admin"},
            headers=admin_headers,
        )

        assert response.status_code == 200
        assert response.json()["status"] == "CLOSED"

    def test_reopen_sends_the_job_back_to_in_progress(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = _disputed_job(client, client_headers, provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "REOPEN", "note": "Needs more work first"},
            headers=admin_headers,
        )

        assert response.status_code == 200
        body = response.json()
        assert body["status"] == "IN_PROGRESS"
        assert body["dispute_resolution"] == "REOPEN"

    def test_reopen_clears_any_prior_payment_confirmation(self, client, register, db_session) -> None:
        """Otherwise a provider who confirmed before the dispute would find
        the job silently pre-confirmed on the next round, without ever
        tapping anything themselves the second time."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")

        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "500.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        # Provider confirms their side before the client disputes it.
        client.post(f"/jobs/{job['id']}/payments/confirm", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/disputes", headers=client_headers)

        client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "REOPEN", "note": "Start over"},
            headers=admin_headers,
        )

        assert client.get(f"/jobs/{job['id']}/payment", headers=client_headers).status_code == 404
        # Complete the work again and confirm the job doesn't silently
        # count the provider's earlier, pre-dispute confirmation.
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        state = client.get(f"/jobs/{job['id']}", headers=client_headers).json()
        assert state["payment_received_confirmed"] is False

    def test_resolving_notifies_both_parties(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = _disputed_job(client, client_headers, provider_headers)

        client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": "Resolved in favor of the provider"},
            headers=admin_headers,
        )

        for headers in (client_headers, provider_headers):
            notifications = client.get("/notifications", headers=headers).json()
            resolved = [n for n in notifications if n["type"] == "DISPUTE_RESOLVED"]
            assert resolved
            assert "Resolved in favor of the provider" in resolved[0]["body"]

    def test_a_note_is_required(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = _disputed_job(client, client_headers, provider_headers)

        response = client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": ""},
            headers=admin_headers,
        )

        assert response.status_code == 422

    def test_cannot_resolve_a_job_that_is_not_disputed(self, client, register, db_session) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "1.00"},
            headers=client_headers,
        ).json()

        response = client.post(
            f"/jobs/{job['id']}/disputes/resolve",
            json={"outcome": "CLOSE", "note": "n/a"},
            headers=admin_headers,
        )

        assert response.status_code == 400

    def test_resolve_on_nonexistent_job_is_404(self, client, register, db_session) -> None:
        admin_headers = register("admin@example.com", role="CLIENT")
        _make_admin(db_session, "admin@example.com")

        response = client.post(
            "/jobs/999999/disputes/resolve",
            json={"outcome": "CLOSE", "note": "n/a"},
            headers=admin_headers,
        )

        assert response.status_code == 404
