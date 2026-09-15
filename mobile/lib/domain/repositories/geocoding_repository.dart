import 'package:sahayog_mobile/domain/entities/geocode_suggestion.dart';

/// Address search and reverse geocoding — proxied through the backend
/// (GET /geocode/autocomplete, GET /geocode/reverse), never called against
/// Geoapify directly. The key that can search costs real quota and stays
/// server-side; this app only ever talks to its own backend for this.
abstract class GeocodingRepository {
  /// Suggestions for partial input, optionally biased toward [nearLatitude]/
  /// [nearLongitude] (the picker's current map center).
  Future<List<GeocodeSuggestion>> search(
    String query, {
    double? nearLatitude,
    double? nearLongitude,
  });

  /// The best address for a coordinate.
  Future<GeocodeSuggestion> reverseGeocode({required double latitude, required double longitude});
}
