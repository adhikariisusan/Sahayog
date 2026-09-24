from app.routers.users import _MAX_SAVED_ADDRESSES


def _create(client, headers, label="Home", lat=27.7, lon=85.3):
    return client.post(
        "/users/me/addresses",
        json={"label": label, "address": f"{label} address", "latitude": lat, "longitude": lon},
        headers=headers,
    )


class TestCreate:
    def test_creates_and_returns_the_address(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = _create(client, headers, label="Home", lat=27.7172, lon=85.3240)

        assert response.status_code == 201
        body = response.json()
        assert body["label"] == "Home"
        assert body["address"] == "Home address"
        assert body["latitude"] == 27.7172
        assert body["longitude"] == 85.324
        assert "id" in body

    def test_requires_authentication(self, client) -> None:
        response = client.post(
            "/users/me/addresses", json={"label": "Home", "address": "x", "latitude": 1, "longitude": 1}
        )

        assert response.status_code == 401

    def test_rejects_an_empty_label(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.post(
            "/users/me/addresses",
            json={"label": "", "address": "x", "latitude": 1, "longitude": 1},
            headers=headers,
        )

        assert response.status_code == 422

    def test_enforces_a_maximum_count(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        for i in range(_MAX_SAVED_ADDRESSES):
            assert _create(client, headers, label=f"Address {i}").status_code == 201

        response = _create(client, headers, label="One too many")

        assert response.status_code == 400
        assert str(_MAX_SAVED_ADDRESSES) in response.json()["detail"]


class TestList:
    def test_returns_only_the_current_users_addresses_newest_first(self, client, register) -> None:
        mine = register("me@example.com", role="CLIENT")
        someone_else = register("other@example.com", role="CLIENT")
        _create(client, mine, label="Home")
        _create(client, mine, label="Office")
        _create(client, someone_else, label="Their place")

        response = client.get("/users/me/addresses", headers=mine)

        assert response.status_code == 200
        labels = [a["label"] for a in response.json()]
        assert labels == ["Office", "Home"]

    def test_empty_when_none_saved(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.get("/users/me/addresses", headers=headers)

        assert response.status_code == 200
        assert response.json() == []

    def test_requires_authentication(self, client) -> None:
        response = client.get("/users/me/addresses")

        assert response.status_code == 401


class TestDelete:
    def test_deletes_an_owned_address(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")
        address_id = _create(client, headers).json()["id"]

        response = client.delete(f"/users/me/addresses/{address_id}", headers=headers)

        assert response.status_code == 204
        assert client.get("/users/me/addresses", headers=headers).json() == []

    def test_cannot_delete_someone_elses_address(self, client, register) -> None:
        owner = register("owner@example.com", role="CLIENT")
        attacker = register("attacker@example.com", role="CLIENT")
        address_id = _create(client, owner).json()["id"]

        response = client.delete(f"/users/me/addresses/{address_id}", headers=attacker)

        assert response.status_code == 404
        # Untouched — still there for the real owner.
        assert len(client.get("/users/me/addresses", headers=owner).json()) == 1

    def test_404_for_a_nonexistent_address(self, client, register) -> None:
        headers = register("client@example.com", role="CLIENT")

        response = client.delete("/users/me/addresses/999999", headers=headers)

        assert response.status_code == 404

    def test_requires_authentication(self, client) -> None:
        response = client.delete("/users/me/addresses/1")

        assert response.status_code == 401
