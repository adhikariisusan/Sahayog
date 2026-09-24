"""A chat header has to name the person on the other side — in both
directions, and from the accepted job, not from a guess."""


def _accepted_job(client, client_headers, provider_headers, title="Fix leaking sink"):
    job = client.post(
        "/jobs",
        json={"title": title, "description": "d", "category_id": 1, "offered_amount": "1000.00"},
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestConversationParticipants:
    def test_each_side_sees_the_other_person_not_themselves(self, client, register) -> None:
        client_headers = register(
            "client@example.com", role="CLIENT", full_name="Sita Sharma"
        )
        provider_headers = register(
            "provider@example.com", role="PROVIDER", full_name="Ram Bahadur"
        )
        job = _accepted_job(client, client_headers, provider_headers)

        as_client = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()
        as_provider = client.get(f"/jobs/{job['id']}/conversation", headers=provider_headers).json()

        assert as_client["other_participant"]["full_name"] == "Ram Bahadur"
        assert as_client["other_participant"]["role"] == "PROVIDER"
        assert as_provider["other_participant"]["full_name"] == "Sita Sharma"
        assert as_provider["other_participant"]["role"] == "CLIENT"

    def test_the_participant_is_the_provider_who_actually_took_the_job(
        self, client, register
    ) -> None:
        """Two providers offered; the header must show the one who won, not
        whoever happened to bid first."""
        client_headers = register("client@example.com", role="CLIENT")
        loser = register("loser@example.com", role="PROVIDER", full_name="Not Chosen")
        winner = register("winner@example.com", role="PROVIDER", full_name="Chosen One")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "900.00"}, headers=loser)
        winning_bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "950.00"}, headers=winner
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{winning_bid['id']}/accept", headers=client_headers)

        conversation = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()

        assert conversation["other_participant"]["full_name"] == "Chosen One"

    def test_a_missing_picture_is_null_not_a_placeholder(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        conversation = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()

        assert conversation["other_participant"]["avatar_url"] is None

    def test_a_picture_set_on_the_profile_reaches_the_other_side(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        client.patch(
            "/users/me", json={"avatar_url": "https://example.com/ram.jpg"}, headers=provider_headers
        )
        job = _accepted_job(client, client_headers, provider_headers)

        conversation = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()

        assert conversation["other_participant"]["avatar_url"] == "https://example.com/ram.jpg"

    def test_the_participant_never_carries_contact_details(self, client, register) -> None:
        """A header needs a name and a face. Phone numbers stay behind the
        contact rules, and emails are nobody else's business."""
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)

        participant = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["other_participant"]

        assert set(participant) == {
            "id",
            "full_name",
            "avatar_url",
            "role",
            "rating_avg",
            "rating_count",
            "jobs_completed_count",
            "created_at",
        }

    def test_the_inbox_carries_the_same_person_job_and_agreed_price(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register(
            "provider@example.com", role="PROVIDER", full_name="Ram Bahadur"
        )
        job = client.post(
            "/jobs",
            json={"title": "Cook lunch", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        bid = client.post(
            f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)

        row = client.get("/users/me/conversations", headers=client_headers).json()[0]

        assert row["other_participant"]["full_name"] == "Ram Bahadur"
        assert row["job_title"] == "Cook lunch"
        assert row["job_status"] == "ACCEPTED"
        # The agreed price, not the asking price.
        assert row["agreed_amount"] == "800.00"

    def test_a_stranger_cannot_read_a_conversation(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        outsider = register("outsider@example.com", role="PROVIDER")
        job = _accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]

        assert client.get(f"/jobs/{job['id']}/conversation", headers=outsider).status_code == 403
        assert client.get(f"/conversations/{conversation_id}", headers=outsider).status_code == 403

    def test_no_conversation_exists_before_an_offer_is_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "1000.00"},
            headers=client_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids", json={"amount": "800.00"}, headers=provider_headers)

        assert client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).status_code == 404
        assert client.get("/users/me/conversations", headers=client_headers).json() == []

    def test_the_opening_message_states_the_agreed_price_and_the_note(
        self, client, register
    ) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = client.post(
            "/jobs",
            json={"title": "Fix tap", "description": "d", "category_id": 1, "offered_amount": "1500.00"},
            headers=client_headers,
        ).json()
        bid = client.post(
            f"/jobs/{job['id']}/bids",
            json={"amount": "2000.00", "note": "Extra plumbing work is required."},
            headers=provider_headers,
        ).json()
        client.post(f"/jobs/{job['id']}/bids/{bid['id']}/accept", headers=client_headers)
        conversation_id = client.get(
            f"/jobs/{job['id']}/conversation", headers=client_headers
        ).json()["id"]

        messages = client.get(
            f"/conversations/{conversation_id}/messages", headers=client_headers
        ).json()

        assert all(m["is_system"] for m in messages)
        assert "Agreed price: Rs. 2,000.00" in messages[0]["body"]
        # Never the asking price.
        assert "1,500.00" not in messages[0]["body"]
        assert "Extra plumbing work is required." in messages[1]["body"]
