/// A straight-line-distance-based estimate from the current user's set
/// location to a job — not a routed travel time. See the backend's
/// app/services/location_service.py docstring for why.
class JobRoute {
  const JobRoute({required this.distanceKm, required this.estimatedTravelTimeMinutes});

  final double distanceKm;
  final int estimatedTravelTimeMinutes;
}
