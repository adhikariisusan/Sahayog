from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.models import User
from app.schemas import GeocodeSuggestion
from app.security import get_current_user
from app.services import geocoding_service
from app.services.geocoding_service import (
    GeocodingNotConfiguredError,
    GeocodingUpstreamError,
)

router = APIRouter(tags=["geocode"])


@router.get("/geocode/autocomplete", response_model=list[GeocodeSuggestion])
async def geocode_autocomplete(
    query: str = Query(min_length=1, max_length=200),
    near_lat: float | None = Query(default=None),
    near_lon: float | None = Query(default=None),
    current_user: User = Depends(get_current_user),
) -> list[GeocodeSuggestion]:
    """Address suggestions as the client types — proxied through Geoapify
    server-side so the mobile app never holds a key that can search (see
    app/services/geocoding_service.py). Auth-required like every other
    route, purely so an anonymous caller can't spend the project's quota.
    """
    try:
        results = await geocoding_service.autocomplete(query, near_lat=near_lat, near_lon=near_lon)
    except GeocodingNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except GeocodingUpstreamError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    return [GeocodeSuggestion(**r) for r in results]


@router.get("/geocode/reverse", response_model=GeocodeSuggestion)
async def geocode_reverse(
    lat: float,
    lon: float,
    current_user: User = Depends(get_current_user),
) -> GeocodeSuggestion:
    """The best address for a coordinate — what the map picker resolves to
    as it's panned or as "use my current location" is used."""
    try:
        result = await geocoding_service.reverse(lat, lon)
    except GeocodingNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except GeocodingUpstreamError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc)) from exc
    return GeocodeSuggestion(**result)
