from sqlalchemy import text


def _seed_category(pg_engine, name, slug):
    with pg_engine.begin() as conn:
        return conn.execute(
            text(
                "INSERT INTO categories (name, slug, is_active, sort_order) "
                "VALUES (:name, :slug, true, 0) RETURNING id"
            ),
            {"name": name, "slug": slug},
        ).scalar_one()


def test_provider_can_set_multiple_categories(client, register, pg_engine) -> None:
    headers = register("provider@example.com", role="PROVIDER")
    plumbing_id = _seed_category(pg_engine, "Plumbing", "plumbing")

    response = client.put("/users/me/categories", json={"category_ids": [1, plumbing_id]}, headers=headers)

    assert response.status_code == 200
    assert {c["id"] for c in response.json()} == {1, plumbing_id}

    get_response = client.get("/users/me/categories", headers=headers)
    assert {c["id"] for c in get_response.json()} == {1, plumbing_id}


def test_client_cannot_set_provider_categories(client, register) -> None:
    headers = register("client@example.com", role="CLIENT")

    response = client.put("/users/me/categories", json={"category_ids": [1]}, headers=headers)

    assert response.status_code == 403


def test_duplicate_category_ids_in_the_request_do_not_error_or_duplicate(client, register) -> None:
    headers = register("provider@example.com", role="PROVIDER")

    response = client.put("/users/me/categories", json={"category_ids": [1, 1, 1]}, headers=headers)

    assert response.status_code == 200
    assert [c["id"] for c in response.json()] == [1]


def test_invalid_category_id_is_rejected(client, register) -> None:
    headers = register("provider@example.com", role="PROVIDER")

    response = client.put("/users/me/categories", json={"category_ids": [999999]}, headers=headers)

    assert response.status_code == 400


def test_setting_categories_replaces_the_previous_set(client, register, pg_engine) -> None:
    headers = register("provider@example.com", role="PROVIDER")
    plumbing_id = _seed_category(pg_engine, "Plumbing", "plumbing")
    client.put("/users/me/categories", json={"category_ids": [1]}, headers=headers)

    response = client.put("/users/me/categories", json={"category_ids": [plumbing_id]}, headers=headers)

    assert response.status_code == 200
    assert [c["id"] for c in response.json()] == [plumbing_id]


def test_provider_with_no_categories_sees_empty_list(client, register) -> None:
    headers = register("provider@example.com", role="PROVIDER")

    response = client.get("/users/me/categories", headers=headers)

    assert response.status_code == 200
    assert response.json() == []


def test_categories_require_authentication(client) -> None:
    response = client.get("/users/me/categories")

    assert response.status_code == 401
