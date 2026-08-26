import 'package:sahayog_mobile/domain/entities/job_route.dart';

/// A thin abstraction over distance/ETA so the concrete method (Haversine
/// today, a real routing service like OSRM/OpenRouteService/Google Maps
/// later) can change without touching call sites. See the backend's
/// app/services/location_service.py for what actually computes this.
abstract class LocationRepository {
  Future<void> updateMyLocation({required double latitude, required double longitude});

  Future<JobRoute> getRoute(String jobId);
}
