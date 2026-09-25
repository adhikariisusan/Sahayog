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


class TestDeleteAccount:
    def test_wrong_password_is_rejected(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT", password="real-pass")

        response = client.post("/users/me/delete", json={"password": "wrong"}, headers=headers)

        assert response.status_code == 400
        # The account is untouched — still reachable with the real password.
        assert client.post("/login", json={"email": "client@example.com", "password": "real-pass"}).status_code == 200

    def test_correct_password_deletes_the_account(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT", password="real-pass", full_name="Real Name")

        response = client.post("/users/me/delete", json={"password": "real-pass"}, headers=headers)
        assert response.status_code == 204

        # The old token is dead — decode_access_token looks up by email, and
        # the email is gone.
        assert client.get("/users/me", headers=headers).status_code == 401
        # Can't log back in with the old email/password either.
        assert client.post("/login", json={"email": "client@example.com", "password": "real-pass"}).status_code == 401

    def test_anonymizes_the_row_rather_than_deleting_it(self, client, register, db_session) -> None:
        from sqlalchemy import text as sql_text

        headers = register("client@example.com", role="CLIENT", password="real-pass", full_name="Real Name")
        client.post("/users/me/delete", json={"password": "real-pass"}, headers=headers)

        row = db_session.execute(
            sql_text("SELECT full_name, email, phone_number, is_deleted, hashed_password FROM users WHERE full_name = 'Deleted User'")
        ).mappings().one()
        assert row["email"] != "client@example.com"
        assert row["email"].startswith("deleted-")
        assert row["phone_number"] == ""
        assert row["is_deleted"] is True
        assert row["hashed_password"] is None

    def test_cancels_the_clients_open_jobs(self, client, register, db_session) -> None:
        from sqlalchemy import text as sql_text

        headers = register("client@example.com", role="CLIENT", password="real-pass")
        job = _create_published_job(client, headers)

        client.post("/users/me/delete", json={"password": "real-pass"}, headers=headers)

        # The old token is dead once the account is deleted (see the other
        # tests), so read the result straight from the database rather than
        # through a route gated by "am I this job's client".
        status_after = db_session.execute(
            sql_text("SELECT status FROM jobs WHERE id = :id"), {"id": job["id"]}
        ).scalar_one()
        assert status_after == "CANCELLED"

    def test_withdraws_the_providers_pending_bids(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER", password="real-pass")
        job = _create_published_job(client, client_headers)
        bid = client.post(f"/jobs/{job['id']}/bids", json={"amount": "1200.00"}, headers=provider_headers).json()

        client.post("/users/me/delete", json={"password": "real-pass"}, headers=provider_headers)

        bids_after = client.get(f"/jobs/{job['id']}/bids", headers=client_headers).json()
        assert bids_after[0]["status"] == "WITHDRAWN"

    def test_google_only_account_needs_no_password(self, client, register, db_session) -> None:
        from sqlalchemy import text as sql_text

        headers = register("google-only@example.com", role="CLIENT")
        db_session.execute(
            sql_text("UPDATE users SET hashed_password = NULL WHERE email = 'google-only@example.com'")
        )
        db_session.commit()

        response = client.post("/users/me/delete", json={}, headers=headers)

        assert response.status_code == 204

    def test_requires_authentication(self, client) -> None:
        response = client.post("/users/me/delete", json={"password": "x"})

        assert response.status_code == 401


class TestDeviceTokens:
    def test_registers_a_new_token(self, client, register, db_session) -> None:
        from sqlalchemy import text as sql_text

        headers = register("client@example.com", role="CLIENT")

        response = client.post(
            "/users/me/device-tokens", json={"token": "abc123", "platform": "ANDROID"}, headers=headers
        )

        assert response.status_code == 204
        row = db_session.execute(
            sql_text("SELECT platform FROM device_tokens WHERE token = 'abc123'")
        ).scalar_one()
        assert row == "ANDROID"

    def test_reregistering_the_same_token_for_a_different_user_reassigns_it(
        self, client, register, db_session
    ) -> None:
        from sqlalchemy import text as sql_text

        first_headers = register("first@example.com", role="CLIENT")
        second_headers = register("second@example.com", role="CLIENT")

        client.post("/users/me/device-tokens", json={"token": "shared-device", "platform": "ANDROID"}, headers=first_headers)
        response = client.post(
            "/users/me/device-tokens", json={"token": "shared-device", "platform": "ANDROID"}, headers=second_headers
        )

        assert response.status_code == 204
        count = db_session.execute(
            sql_text("SELECT count(*) FROM device_tokens WHERE token = 'shared-device'")
        ).scalar_one()
        assert count == 1  # reassigned, not duplicated

    def test_unregister_removes_the_token(self, client, register, db_session) -> None:
        from sqlalchemy import text as sql_text

        headers = register("client@example.com", role="CLIENT")
        client.post("/users/me/device-tokens", json={"token": "abc123", "platform": "IOS"}, headers=headers)

        response = client.post("/users/me/device-tokens/unregister", json={"token": "abc123"}, headers=headers)

        assert response.status_code == 204
        count = db_session.execute(
            sql_text("SELECT count(*) FROM device_tokens WHERE token = 'abc123'")
        ).scalar_one()
        assert count == 0

    def test_unregister_cannot_remove_someone_elses_token(self, client, register, db_session) -> None:
        from sqlalchemy import text as sql_text

        owner_headers = register("owner@example.com", role="CLIENT")
        other_headers = register("other@example.com", role="CLIENT")
        client.post("/users/me/device-tokens", json={"token": "abc123", "platform": "IOS"}, headers=owner_headers)

        client.post("/users/me/device-tokens/unregister", json={"token": "abc123"}, headers=other_headers)

        count = db_session.execute(
            sql_text("SELECT count(*) FROM device_tokens WHERE token = 'abc123'")
        ).scalar_one()
        assert count == 1  # untouched

    def test_requires_authentication(self, client) -> None:
        response = client.post("/users/me/device-tokens", json={"token": "x", "platform": "ANDROID"})

        assert response.status_code == 401
