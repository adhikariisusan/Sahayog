def _create_job(
    client,
    headers,
    title="Fix leaking sink",
    description="Kitchen tap",
    category_id=1,
    offered_amount="100.00",
):
    return client.post(
        "/jobs",
        json={
            "title": title,
            "description": description,
            "category_id": category_id,
            "offered_amount": offered_amount,
        },
        headers=headers,
    )


def _publish(client, headers, job_id):
    return client.post(f"/jobs/{job_id}/transitions", json={"target_status": "PUBLISHED"}, headers=headers)


def _bid(client, headers, job_id, amount, note=None):
    payload = {"amount": amount}
    if note is not None:
        payload["note"] = note
    return client.post(f"/jobs/{job_id}/bids", json=payload, headers=headers)


def _job(client, headers, job_id):
    """A job's current server-side state. GET /jobs is the discovery feed
    (open jobs the caller could take, never their own), so a client checking
    on their own request reads it directly."""
    return client.get(f"/jobs/{job_id}", headers=headers).json()


class TestAcceptBid:
    def test_owner_can_accept_a_pending_bid_and_job_moves_to_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=client_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "ACCEPTED"

        job = _job(client, client_headers, job_id)
        assert job["status"] == "ACCEPTED"
        assert job["accepted_bid_id"] == bid_id
        # The agreed price is the accepted offer's amount, never the amount
        # the client originally asked for.
        assert job["agreed_amount"] == "90.00"
        assert job["offered_amount"] == "100.00"

    def test_accepting_one_providers_offer_declines_every_other_live_offer(
        self, client, register
    ) -> None:
        """A single-provider job has exactly one winner. The losing offers are
        settled in the same transaction rather than left PENDING forever,
        which is what used to leave other providers looking at "waiting for
        the client" on a job that was already gone — and what would have let
        a stale screen try to accept a second provider."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_a = _bid(client, provider_a, job_id, "90.00").json()["id"]
        bid_b = _bid(client, provider_b, job_id, "95.00").json()["id"]

        client.post(f"/jobs/{job_id}/bids/{bid_a}/accept", headers=client_headers)
        second_accept = client.post(f"/jobs/{job_id}/bids/{bid_b}/accept", headers=client_headers)

        assert second_accept.status_code == 400
        bids = {b["id"]: b["status"] for b in client.get(f"/jobs/{job_id}/bids", headers=client_headers).json()}
        assert bids[bid_a] == "ACCEPTED"
        assert bids[bid_b] == "REJECTED"

    def test_accept_at_asking_price_is_just_a_bid_equal_to_asking_price(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers, offered_amount="100.00").json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "100.00").json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=client_headers)

        assert response.status_code == 200

    def test_non_owner_cannot_accept_a_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=other_headers)

        assert response.status_code == 403
        assert response.json()["detail"] == "Only the job's client can accept an offer"

    def test_bidder_cannot_accept_their_own_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=provider_headers)

        assert response.status_code == 403

    def test_re_accepting_the_same_bid_is_idempotent_not_an_error(self, client, register) -> None:
        """A double tap, or a retry after the first response was lost, must
        land on the same acceptance — not a confusing error on an action the
        user already completed successfully."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]
        client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=client_headers)

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=client_headers)

        assert response.status_code == 200
        assert response.json()["status"] == "ACCEPTED"
        assert _job(client, client_headers, job_id)["accepted_bid_id"] == bid_id
        # Exactly one conversation, one acceptance, one agreed price.
        assert _job(client, client_headers, job_id)["agreed_amount"] == "90.00"

    def test_accepting_an_already_rejected_bid_is_400(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("a@example.com", role="PROVIDER")
        provider_b = register("b@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_a = _bid(client, provider_a, job_id, "90.00").json()["id"]
        bid_b = _bid(client, provider_b, job_id, "95.00").json()["id"]
        client.post(f"/jobs/{job_id}/bids/{bid_a}/accept", headers=client_headers)

        response = client.post(f"/jobs/{job_id}/bids/{bid_b}/accept", headers=client_headers)

        assert response.status_code == 400

    def test_accepting_a_nonexistent_bid_id_is_404(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job_id = _create_job(client, client_headers).json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/999999/accept", headers=client_headers)

        assert response.status_code == 404

    def test_accepting_a_bid_for_the_wrong_job_is_404(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_a = _create_job(client, client_headers, title="Job A").json()["id"]
        job_b = _create_job(client, client_headers, title="Job B").json()["id"]
        _publish(client, client_headers, job_a)
        bid_id = _bid(client, provider_headers, job_a, "90.00").json()["id"]

        response = client.post(f"/jobs/{job_b}/bids/{bid_id}/accept", headers=client_headers)

        assert response.status_code == 404

    def test_accept_requires_authentication(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept")

        assert response.status_code == 401
