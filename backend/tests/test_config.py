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
