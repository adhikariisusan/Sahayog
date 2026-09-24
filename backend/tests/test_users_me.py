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
        assert body["phone_number"] == "+9779800000000"
        assert body["jobs_completed_count"] == 0
        assert body["rating_avg"] is None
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


class TestChangePassword:
    def test_wrong_current_password_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post(
            "/users/me/change-password",
            json={"current_password": "not-the-real-one", "new_password": "brand-new-pass"},
            headers=headers,
        )

        assert response.status_code == 400

    def test_correct_current_password_changes_it(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT", password="original-pass")

        response = client.post(
            "/users/me/change-password",
            json={"current_password": "original-pass", "new_password": "brand-new-pass"},
            headers=headers,
        )
        assert response.status_code == 204

        # The old password no longer works; the new one logs in fine.
        assert client.post("/login", json={"email": "client@example.com", "password": "original-pass"}).status_code == 401
        assert client.post("/login", json={"email": "client@example.com", "password": "brand-new-pass"}).status_code == 200

    def test_requires_authentication(self, client) -> None:
        response = client.post(
            "/users/me/change-password",
            json={"current_password": "x", "new_password": "y"},
        )

        assert response.status_code == 401


class TestUploadAvatar:
    def test_valid_image_is_uploaded_and_set_as_avatar(self, client, register, s3_bucket) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post(
            "/users/me/avatar",
            files={"file": ("me.jpg", b"fake-avatar-bytes", "image/jpeg")},
            headers=headers,
        )

        assert response.status_code == 200
        body = response.json()
        assert body["avatar_url"].startswith("https://test-attachments.example.com/avatars/")

        stored_key = body["avatar_url"].removeprefix("https://test-attachments.example.com/")
        stored = s3_bucket.get_object(Bucket="sahayog-test-attachments", Key=stored_key)
        assert stored["Body"].read() == b"fake-avatar-bytes"

    def test_unsupported_mime_type_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post(
            "/users/me/avatar",
            files={"file": ("me.gif", b"whatever", "image/gif")},
            headers=headers,
        )

        assert response.status_code == 400

    def test_requires_authentication(self, client) -> None:
        response = client.post("/users/me/avatar", files={"file": ("me.jpg", b"x", "image/jpeg")})

        assert response.status_code == 401


class TestUserStats:
    def test_client_stats(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        _create_published_job(client, headers)
        _create_published_job(client, headers)

        response = client.get("/users/me/stats", headers=headers)

        assert response.status_code == 200
        body = response.json()
        assert body["role"] == "CLIENT"
        assert body["jobs_posted_count"] == 2
        assert body["active_requests_count"] == 2
        assert body["jobs_closed_count"] == 0

    def test_provider_stats_count_bids_and_accepted_offers(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_published_job(client, client_headers)
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "1200.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        response = client.get("/users/me/stats", headers=provider_headers)

        assert response.status_code == 200
        body = response.json()
        assert body["role"] == "PROVIDER"
        assert body["jobs_bid_count"] == 1
        assert body["jobs_accepted_count"] == 1
        assert body["jobs_completed_count"] == 0

    def test_requires_authentication(self, client) -> None:
        response = client.get("/users/me/stats")

        assert response.status_code == 401
