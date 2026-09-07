def _create_published_job(client, client_headers, offered_amount="1000.00"):
    return client.post(
        "/jobs",
        json={
            "title": "Fix leaking sink",
            "description": "Kitchen tap",
            "category_id": 1,
            "offered_amount": offered_amount,
        },
        headers=client_headers,
    ).json()


def _create_accepted_job(client, client_headers, provider_headers):
    job = _create_published_job(client, client_headers)
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestNotifications:
    def test_provider_is_notified_when_the_client_accepts_their_counter_offer(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers
        ).json()

        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        notifications = client.get("/notifications", headers=provider_headers).json()
        accepted = [n for n in notifications if n["type"] == "OFFER_ACCEPTED"]
        assert accepted
        # The amount in the notification is the amount that was agreed, not
        # the price the client originally asked for.
        assert "Rs. 800.00" in accepted[0]["body"]
        assert "1,000.00" not in accepted[0]["body"]

    def test_client_is_notified_when_a_provider_takes_the_job_at_the_asking_price(
        self, client, register
    ) -> None:
        """Previously nothing at all reached the client here — the job just
        silently became accepted, which is what made it look as though the
        app had agreed to something on their behalf."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        notifications = client.get("/notifications", headers=client_headers).json()
        accepted = [n for n in notifications if n["type"] == "JOB_ACCEPTED"]
        assert accepted
        assert "Rs. 1,000.00" in accepted[0]["body"]
        assert client.get(f"/jobs/{job['id']}", headers=client_headers).json()["agreed_amount"] == "1000.00"

    def test_a_different_price_notifies_the_client_as_a_counter_offer(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="100.00")

        client.post(f"/jobs/{job['id']}/bids", json={"amount": "120.00"}, headers=provider_headers)

        notifications = client.get("/notifications", headers=client_headers).json()
        counters = [n for n in notifications if n["type"] == "COUNTER_OFFER_RECEIVED"]
        assert counters
        assert "Rs. 120.00" in counters[0]["body"]
        # And crucially it does not claim anything was accepted.
        assert "accepted" not in counters[0]["body"].lower()
        assert not any(n["type"] in ("JOB_ACCEPTED", "OFFER_ACCEPTED") for n in notifications)

    def test_an_offer_at_the_asking_price_notifies_the_client_as_a_plain_offer(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers, offered_amount="100.00")

        client.post(f"/jobs/{job['id']}/bids", json={"amount": "100.00"}, headers=provider_headers)

        types = {n["type"] for n in client.get("/notifications", headers=client_headers).json()}
        assert "OFFER_RECEIVED" in types
        assert "COUNTER_OFFER_RECEIVED" not in types

    def test_provider_is_notified_when_their_offer_is_declined(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers
        ).json()

        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/reject", headers=client_headers)

        types = {n["type"] for n in client.get("/notifications", headers=provider_headers).json()}
        assert "OFFER_REJECTED" in types

    def test_client_is_notified_when_work_starts_and_completes(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        notifications = client.get("/notifications", headers=client_headers).json()
        types = {n["type"] for n in notifications}
        assert "JOB_STARTED" in types
        assert "JOB_COMPLETED" in types

    def test_provider_is_notified_when_coins_are_earned(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)

        notifications = client.get("/notifications", headers=provider_headers).json()
        assert any(n["type"] == "COINS_EARNED" for n in notifications)

    def test_user_only_sees_their_own_notifications(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        _create_accepted_job(client, client_headers, provider_headers)

        client_notifications = client.get("/notifications", headers=client_headers).json()
        assert all(n["type"] != "COINS_EARNED" for n in client_notifications)

    def test_mark_notification_as_read(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        notification = client.get("/notifications", headers=provider_headers).json()[0]
        assert notification["is_read"] is False

        response = client.post(f"/notifications/{notification['id']}/read", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["is_read"] is True

    def test_cannot_mark_another_users_notification_as_read(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        client.post(f"/jobs/{job['id']}/start", headers=provider_headers)
        client.post(f"/jobs/{job['id']}/complete", headers=provider_headers)
        notification = client.get("/notifications", headers=provider_headers).json()[0]

        response = client.post(f"/notifications/{notification['id']}/read", headers=client_headers)

        assert response.status_code == 404

    def test_notifications_require_authentication(self, client) -> None:
        response = client.get("/notifications")

        assert response.status_code == 401
