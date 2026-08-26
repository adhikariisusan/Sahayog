import math

# No PostGIS extension is installed on this dev machine's Postgres (only the
# unused Docker image has it) — see app/models.py's Job docstring. Distance
# uses the Haversine great-circle formula on real stored coordinates: a real
# calculation, not spatially indexed, not a fake/random value.
_EARTH_RADIUS_KM = 6371.0

# A rough, documented assumption used only to turn a straight-line distance
# into an ETA when no real routing service is configured — not a routed
# travel time. See get_estimated_travel_time_minutes.
_ASSUMED_AVERAGE_SPEED_KMH = 20.0


def haversine_distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Great-circle distance between two coordinates, in kilometers."""
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lon2 - lon1)

    a = math.sin(delta_phi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(delta_lambda / 2) ** 2
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
    return _EARTH_RADIUS_KM * c


def estimate_travel_time_minutes(distance_km: float) -> int:
    """A straight-line-distance-based ETA estimate — not a routed travel
    time. No routing service (OSRM/OpenRouteService/Google) is configured
    in this project; swapping one in means replacing this function's body,
    not any of its callers (see app/schemas.py's JobLocationRead docstring
    for how this is surfaced to the client as an estimate)."""
    hours = distance_km / _ASSUMED_AVERAGE_SPEED_KMH
    return max(1, round(hours * 60))
