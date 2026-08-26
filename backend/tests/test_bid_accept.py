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


def _bid(client, headers, job_id, amount):
    return client.post(f"/jobs/{job_id}/bids", json={"amount": amount}, headers=headers)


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

        job = next(j for j in client.get("/jobs", headers=client_headers).json() if j["id"] == job_id)
        assert job["status"] == "ACCEPTED"
        assert job["accepted_bid_id"] == bid_id

    def test_accepting_one_bid_leaves_other_pending_bids_unaffected_but_unacceptable(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_a = _bid(client, provider_headers, job_id, "90.00").json()["id"]
        bid_b = _bid(client, provider_headers, job_id, "95.00").json()["id"]

        client.post(f"/jobs/{job_id}/bids/{bid_a}/accept", headers=client_headers)
        second_accept = client.post(f"/jobs/{job_id}/bids/{bid_b}/accept", headers=client_headers)

        assert second_accept.status_code == 400
        bids = {b["id"]: b["status"] for b in client.get(f"/jobs/{job_id}/bids", headers=client_headers).json()}
        assert bids[bid_a] == "ACCEPTED"
        assert bids[bid_b] == "PENDING"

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
        assert response.json()["detail"] == "Only the job's client can accept a bid"

    def test_bidder_cannot_accept_their_own_bid(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=provider_headers)

        assert response.status_code == 403

    def test_accepting_an_already_accepted_bid_is_400(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_id = _bid(client, provider_headers, job_id, "90.00").json()["id"]
        client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=client_headers)

        response = client.post(f"/jobs/{job_id}/bids/{bid_id}/accept", headers=client_headers)

        assert response.status_code == 400

    def test_accepting_a_rejected_bid_is_400(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job_id = _create_job(client, client_headers).json()["id"]
        _publish(client, client_headers, job_id)
        bid_a = _bid(client, provider_headers, job_id, "90.00").json()["id"]
        bid_b = _bid(client, provider_headers, job_id, "95.00").json()["id"]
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
