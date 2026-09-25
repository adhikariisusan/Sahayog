from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.database import engine
from app.routers import (
    auth,
    categories,
    conversations,
    geocode,
    jobs,
    notifications,
    users,
    wallet,
)
from app.schema_check import verify_schema_is_current


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncIterator[None]:
    """Check once, at startup, that the database is actually migrated.

    Without this a checkout ahead of its database answers every single
    request with a 500 and an `UndefinedColumn` in the log — nothing on the
    surface says "you forgot to run the migrations". See app/schema_check.py.
    """
    verify_schema_is_current(engine, strict=settings.environment == "production")
    yield


app = FastAPI(title="Sahayog API", lifespan=lifespan)

# Flutter web (flutter run -d chrome) calls this API from a browser origin, which is
# subject to CORS unlike native/mobile clients. flutter run picks a random localhost
# port each time, so dev origins are matched by regex; production origins must be set
# explicitly via CORS_ALLOWED_ORIGINS.
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_allowed_origins_list,
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?" if settings.environment == "development" else None,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(users.router)
app.include_router(geocode.router)
app.include_router(categories.router)
app.include_router(jobs.router)
app.include_router(conversations.router)
app.include_router(wallet.router)
app.include_router(notifications.router)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}
