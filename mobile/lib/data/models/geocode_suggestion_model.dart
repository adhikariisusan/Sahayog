import 'package:sahayog_mobile/domain/entities/geocode_suggestion.dart';

class GeocodeSuggestionModel extends GeocodeSuggestion {
  const GeocodeSuggestionModel({required super.formatted, required super.latitude, required super.longitude});

  factory GeocodeSuggestionModel.fromJson(Map<String, dynamic> json) {
    return GeocodeSuggestionModel(
      formatted: json['formatted'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }
}
