from sqlalchemy import text


def _create_published_job(client, headers, offered_amount="1000.00"):
    job = client.post(
        "/jobs",
        json={"title": "t", "description": "d", "category_id": 1, "offered_amount": offered_amount},
        headers=headers,
    ).json()
    client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=headers)
    return job


class TestGetMe:
    def test_returns_the_current_users_profile(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER", full_name="Ram Provider")

        response = client.get("/users/me", headers=headers)

        assert response.status_code == 200
        body = response.json()
        assert body["email"] == "provider@example.com"
        assert body["full_name"] == "Ram Provider"
        assert body["role"] == "PROVIDER"
        assert "hashed_password" not in body

    def test_requires_authentication(self, client) -> None:
        response = client.get("/users/me")

        assert response.status_code == 401

    def test_is_admin_defaults_to_false(self, client, register) -> None:
        headers = register("nobody@example.com", role="CLIENT")

        response = client.get("/users/me", headers=headers)

        assert response.json()["is_admin"] is False

    def test_is_admin_reflects_a_flag_set_directly_in_the_database(
        self, client, register, db_session
    ) -> None:
        """There's no signup path that sets this — an admin account is made
        by flipping the column directly, same mechanism this test uses."""
        headers = register("admin@example.com", role="CLIENT")
        db_session.execute(text("UPDATE users SET is_admin = true WHERE email = :email"), {"email": "admin@example.com"})
        db_session.commit()

        response = client.get("/users/me", headers=headers)

        assert response.json()["is_admin"] is True


class TestListMyBids:
    def test_returns_bids_submitted_by_the_current_provider(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "1200.00"}, headers=provider_headers)

        response = client.get("/users/me/bids", headers=provider_headers)

        assert response.status_code == 200
        amounts = [b["amount"] for b in response.json()]
        assert amounts == ["1200.00"]

    def test_does_not_return_other_providers_bids(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_a = register("provider_a@example.com", role="PROVIDER")
        provider_b = register("provider_b@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "1200.00"}, headers=provider_a)

        response = client.get("/users/me/bids", headers=provider_b)

        assert response.status_code == 200
        assert response.json() == []

    def test_empty_when_no_bids_submitted(self, client, register) -> None:
        headers = register("provider@example.com", role="PROVIDER")

        response = client.get("/users/me/bids", headers=headers)

        assert response.status_code == 200
        assert response.json() == []

    def test_requires_authentication(self, client) -> None:
        response = client.get("/users/me/bids")

        assert response.status_code == 401
