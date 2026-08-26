def _create_accepted_job(client, client_headers, provider_headers):
    job = client.post(
        "/jobs",
        json={"title": "Fix leaking sink", "description": "Kitchen tap", "category_id": 1, "offered_amount": "1000.00"},
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers)
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestNotifications:
    def test_provider_is_notified_when_their_offer_is_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        _create_accepted_job(client, client_headers, provider_headers)

        notifications = client.get("/notifications", headers=provider_headers).json()

        assert any(n["type"] == "OFFER_ACCEPTED" for n in notifications)

    def test_client_is_notified_when_a_new_offer_arrives(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "100.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers)

        client.post(f"/jobs/{job['id']}/bids", json={"amount": "120.00"}, headers=provider_headers)

        notifications = client.get("/notifications", headers=client_headers).json()
        assert any(n["type"] == "OFFER_RECEIVED" for n in notifications)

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
        assert all(n["type"] != "OFFER_ACCEPTED" for n in client_notifications)

    def test_mark_notification_as_read(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        _create_accepted_job(client, client_headers, provider_headers)
        notification = client.get("/notifications", headers=provider_headers).json()[0]
        assert notification["is_read"] is False

        response = client.post(f"/notifications/{notification['id']}/read", headers=provider_headers)

        assert response.status_code == 200
        assert response.json()["is_read"] is True

    def test_cannot_mark_another_users_notification_as_read(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        _create_accepted_job(client, client_headers, provider_headers)
        notification = client.get("/notifications", headers=provider_headers).json()[0]

        response = client.post(f"/notifications/{notification['id']}/read", headers=client_headers)

        assert response.status_code == 404

    def test_notifications_require_authentication(self, client) -> None:
        response = client.get("/notifications")

        assert response.status_code == 401
