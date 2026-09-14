"""Address search and reverse geocoding, proxied through Geoapify.

Mirrors app/services/storage_service.py's shape deliberately: an external
API wrapper gets its own service file, config comes from `Settings`, and a
missing/misconfigured credential is a distinct error from the upstream
service itself failing.

The Geoapify key never reaches the mobile client through this path — the
app calls our own /geocode/* routes, which call Geoapify from here, entirely
server-side. This is the whole reason this file exists rather than letting
mobile call Geoapify directly: the key that can search and reverse-geocode
(real, metered quota) stays off the device. Only a separate, lower-privilege
tile-loading key is ever shipped to mobile (see mobile's core/app_config.dart)
— that one is unavoidable, since a slippy map requests tiles directly.
"""

from __future__ import annotations

import httpx

from app.config import settings

_BASE_URL = "https://api.geoapify.com/v1/geocode"


class GeocodingNotConfiguredError(Exception):
    """GEOAPIFY_API_KEY isn't set (HTTP 503 at the route)."""


class GeocodingUpstreamError(Exception):
    """Geoapify itself failed, timed out, or rate-limited us (HTTP 502)."""


def _require_configured() -> None:
    if not settings.geoapify_configured:
        raise GeocodingNotConfiguredError(
            "Address search is not configured — set GEOAPIFY_API_KEY before calling /geocode/*."
        )


async def _get(path: str, params: dict[str, str | float]) -> dict:
    _require_configured()
    # Deliberately NOT format=json — that switches Geoapify to a flat
    # {"results": [...]} shape instead of GeoJSON's {"features": [{"properties": ...}]}.
    # _suggestion() below is written against the GeoJSON shape, which is
    # what every endpoint returns by default.
    query = {**params, "apiKey": settings.geoapify_api_key}
    try:
        async with httpx.AsyncClient(timeout=settings.geoapify_request_timeout_seconds) as client:
            response = await client.get(f"{_BASE_URL}/{path}", params=query)
    except httpx.TimeoutException as exc:
        raise GeocodingUpstreamError("Address search timed out. Please try again.") from exc
    except httpx.HTTPError as exc:
        raise GeocodingUpstreamError("Unable to reach the address search service.") from exc

    if response.status_code == 429:
        raise GeocodingUpstreamError("Too many address searches right now. Please wait a moment.")
    if response.status_code >= 400:
        raise GeocodingUpstreamError(f"Address search failed ({response.status_code}).")
    return response.json()


def _suggestion(result: dict) -> dict:
    return {
        "formatted": result.get("formatted") or result.get("address_line1") or "Unknown location",
        "latitude": result["lat"],
        "longitude": result["lon"],
    }


async def autocomplete(
    query: str, *, near_lat: float | None = None, near_lon: float | None = None
) -> list[dict]:
    """Address suggestions for partial input, optionally biased toward a
    point (the picker's current map center) so results are locally relevant
    rather than globally ranked."""
    params: dict[str, str | float] = {"text": query}
    if near_lat is not None and near_lon is not None:
        # Geoapify's bias syntax: nearer results are ranked higher, not
        # excluded — a real match far from the bias point still surfaces.
        params["bias"] = f"proximity:{near_lon},{near_lat}"

    body = await _get("autocomplete", params)
    return [_suggestion(feature["properties"]) for feature in body.get("features", [])]


async def reverse(lat: float, lon: float) -> dict:
    """The single best address for a coordinate — what the picker resolves
    to as the map is panned."""
    body = await _get("reverse", {"lat": lat, "lon": lon})
    features = body.get("features", [])
    if not features:
        return {"formatted": f"{lat:.5f}, {lon:.5f}", "latitude": lat, "longitude": lon}
    return _suggestion(features[0]["properties"])
