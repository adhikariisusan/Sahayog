import 'package:sahayog_mobile/domain/entities/job_route.dart';

class JobRouteModel extends JobRoute {
  const JobRouteModel({required super.distanceKm, required super.estimatedTravelTimeMinutes});

  factory JobRouteModel.fromJson(Map<String, dynamic> json) {
    return JobRouteModel(
      distanceKm: (json['distance_km'] as num).toDouble(),
      estimatedTravelTimeMinutes: json['estimated_travel_time_minutes'] as int,
    );
  }
}
