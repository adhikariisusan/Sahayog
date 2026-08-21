import pytest

from app.config import DEV_JWT_SECRET_KEY, Settings


def test_refuses_the_dev_jwt_secret_in_production() -> None:
    with pytest.raises(ValueError, match="JWT_SECRET_KEY"):
        Settings(environment="production", jwt_secret_key=DEV_JWT_SECRET_KEY)


def test_allows_a_real_secret_in_production() -> None:
    settings = Settings(environment="production", jwt_secret_key="a-real-random-secret-value")

    assert settings.environment == "production"
    assert settings.jwt_secret_key == "a-real-random-secret-value"


def test_allows_the_dev_secret_in_development() -> None:
    settings = Settings(environment="development", jwt_secret_key=DEV_JWT_SECRET_KEY)

    assert settings.jwt_secret_key == DEV_JWT_SECRET_KEY


def test_cors_allowed_origins_list_parses_comma_separated_values() -> None:
    settings = Settings(cors_allowed_origins=" https://a.example.com ,https://b.example.com,")

    assert settings.cors_allowed_origins_list == ["https://a.example.com", "https://b.example.com"]


def test_cors_allowed_origins_list_is_empty_by_default() -> None:
    settings = Settings()

    assert settings.cors_allowed_origins_list == []
