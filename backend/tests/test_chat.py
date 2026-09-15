def _create_accepted_job(client, client_headers, provider_headers):
    job = client.post(
        "/jobs",
        json={"title": "Fix leaking sink", "description": "Kitchen tap", "category_id": 1, "offered_amount": "1000.00"},
        headers=client_headers,
    ).json()
    client.post(f"/jobs/{job['id']}/transitions", json={"target_status": "PUBLISHED"}, headers=client_headers)
    client.post(f"/jobs/{job['id']}/bids/accept-offer", headers=provider_headers)
    return job


class TestConversationCreation:
    def test_conversation_is_created_automatically_when_a_bid_is_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers)

        assert response.status_code == 200
        body = response.json()
        assert body["job_id"] == job["id"]

    def test_no_conversation_before_a_bid_is_accepted(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        job = client.post(
            "/jobs",
            json={"title": "t", "description": "d", "category_id": 1, "offered_amount": "100.00"},
            headers=client_headers,
        ).json()

        response = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers)

        assert response.status_code == 404

    def test_unrelated_user_cannot_view_the_conversation(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_headers = register("other@example.com", role="CLIENT")
        job = _create_accepted_job(client, client_headers, provider_headers)

        response = client.get(f"/jobs/{job['id']}/conversation", headers=other_headers)

        assert response.status_code == 403


class TestListMyConversations:
    def test_lists_conversations_for_both_participants(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)

        client_view = client.get("/users/me/conversations", headers=client_headers).json()
        provider_view = client.get("/users/me/conversations", headers=provider_headers).json()

        assert [c["job_id"] for c in client_view] == [job["id"]]
        assert [c["job_id"] for c in provider_view] == [job["id"]]

    def test_unrelated_user_sees_no_conversations(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_headers = register("other@example.com", role="CLIENT")
        _create_accepted_job(client, client_headers, provider_headers)

        response = client.get("/users/me/conversations", headers=other_headers)

        assert response.json() == []

    def test_requires_authentication(self, client) -> None:
        response = client.get("/users/me/conversations")

        assert response.status_code == 401


class TestMessages:
    def test_client_and_provider_can_exchange_messages(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()["id"]

        client.post(
            f"/conversations/{conversation_id}/messages",
            json={"body": "Hi, I can come tomorrow at 11."},
            headers=client_headers,
        )
        response = client.post(
            f"/conversations/{conversation_id}/messages",
            json={"body": "Sounds good!"},
            headers=provider_headers,
        )

        assert response.status_code == 201

        messages = client.get(f"/conversations/{conversation_id}/messages", headers=client_headers).json()
        # The thread opens with a system line recording what was actually
        # agreed, so neither side has to remember the price from a
        # notification. Only the typed messages are attributed to people.
        assert messages[0]["is_system"] is True
        assert "Agreed price: Rs. 1,000.00" in messages[0]["body"]
        typed = [m["body"] for m in messages if not m["is_system"]]
        assert typed == ["Hi, I can come tomorrow at 11.", "Sounds good!"]

    def test_unrelated_user_cannot_read_messages(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_headers = register("other_provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()["id"]

        response = client.get(f"/conversations/{conversation_id}/messages", headers=other_headers)

        assert response.status_code == 403

    def test_unrelated_user_cannot_send_messages(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_headers = register("other_provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()["id"]

        response = client.post(
            f"/conversations/{conversation_id}/messages", json={"body": "hi"}, headers=other_headers
        )

        assert response.status_code == 403

    def test_nonexistent_conversation_is_404(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.get("/conversations/999999/messages", headers=headers)

        assert response.status_code == 404

    def test_empty_message_body_is_rejected(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()["id"]

        response = client.post(
            f"/conversations/{conversation_id}/messages", json={"body": ""}, headers=client_headers
        )

        assert response.status_code == 422


class TestWebSocketChat:
    def test_messages_sent_over_the_websocket_are_persisted_and_broadcast(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()["id"]

        client_token = client_headers["Authorization"].removeprefix("Bearer ")
        provider_token = provider_headers["Authorization"].removeprefix("Bearer ")

        with client.websocket_connect(
            f"/ws/conversations/{conversation_id}?token={client_token}"
        ) as client_ws:
            with client.websocket_connect(
                f"/ws/conversations/{conversation_id}?token={provider_token}"
            ) as provider_ws:
                client_ws.send_json({"body": "Hi, I can come tomorrow at 11."})
                received_by_provider = provider_ws.receive_json()
                assert received_by_provider["body"] == "Hi, I can come tomorrow at 11."
                # The mobile chat UI renders a timestamp on each bubble —
                # the broadcast has to carry it, not just the REST response.
                assert received_by_provider["created_at"] is not None

        messages = client.get(f"/conversations/{conversation_id}/messages", headers=client_headers).json()
        assert messages[-1]["body"] == "Hi, I can come tomorrow at 11."

    def test_websocket_rejects_an_unrelated_user(self, client, register) -> None:
        client_headers = register("client@example.com", role="CLIENT")
        provider_headers = register("provider@example.com", role="PROVIDER")
        other_headers = register("other_provider@example.com", role="PROVIDER")
        job = _create_accepted_job(client, client_headers, provider_headers)
        conversation_id = client.get(f"/jobs/{job['id']}/conversation", headers=client_headers).json()["id"]
        other_token = other_headers["Authorization"].removeprefix("Bearer ")

        from starlette.websockets import WebSocketDisconnect

        raised = False
        try:
            with client.websocket_connect(f"/ws/conversations/{conversation_id}?token={other_token}"):
                pass
        except WebSocketDisconnect:
            raised = True
        assert raised
