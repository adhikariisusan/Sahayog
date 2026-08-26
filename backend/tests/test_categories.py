from sqlalchemy import text


def _seed_category(pg_engine, name, slug, parent_slug=None, is_active=True):
    with pg_engine.begin() as conn:
        parent_id = None
        if parent_slug is not None:
            parent_id = conn.execute(
                text("SELECT id FROM categories WHERE slug = :slug"), {"slug": parent_slug}
            ).scalar_one()
        return conn.execute(
            text(
                "INSERT INTO categories (name, slug, parent_category_id, is_active, sort_order) "
                "VALUES (:name, :slug, :parent_id, :is_active, 0) RETURNING id"
            ),
            {"name": name, "slug": slug, "parent_id": parent_id, "is_active": is_active},
        ).scalar_one()


def test_default_seeded_category_exists(client, register, pg_engine) -> None:
    headers = register("client@example.com", role="CLIENT")

    response = client.get("/categories", headers=headers)

    assert response.status_code == 200
    slugs = {c["slug"] for c in response.json()}
    assert "cooking" in slugs


def test_parent_child_relationship_is_exposed(client, register, pg_engine) -> None:
    headers = register("client@example.com", role="CLIENT")
    child_id = _seed_category(pg_engine, "Dish Washing", "dish_washing", parent_slug="cooking")

    response = client.get(f"/categories/{child_id}", headers=headers)

    assert response.status_code == 200
    body = response.json()
    assert body["slug"] == "dish_washing"
    root_id = client.get("/categories", headers=headers).json()
    cooking_id = next(c["id"] for c in root_id if c["slug"] == "cooking")
    assert body["parent_category_id"] == cooking_id


def test_inactive_categories_are_excluded_from_the_list(client, register, pg_engine) -> None:
    headers = register("client@example.com", role="CLIENT")
    _seed_category(pg_engine, "Retired Category", "retired_category", is_active=False)

    response = client.get("/categories", headers=headers)

    slugs = {c["slug"] for c in response.json()}
    assert "retired_category" not in slugs


def test_inactive_category_can_still_be_fetched_directly_by_id(client, register, pg_engine) -> None:
    headers = register("client@example.com", role="CLIENT")
    category_id = _seed_category(pg_engine, "Retired Category", "retired_category_2", is_active=False)

    response = client.get(f"/categories/{category_id}", headers=headers)

    assert response.status_code == 200
    assert response.json()["is_active"] is False


def test_nonexistent_category_is_404(client, register) -> None:
    headers = register("client@example.com", role="CLIENT")

    response = client.get("/categories/999999", headers=headers)

    assert response.status_code == 404


def test_categories_require_authentication(client) -> None:
    response = client.get("/categories")

    assert response.status_code == 401
