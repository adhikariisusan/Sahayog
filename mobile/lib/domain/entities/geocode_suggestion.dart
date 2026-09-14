/// One address result — an autocomplete candidate, or the single best match
/// for a reverse-geocoded coordinate. Mirrors the backend's
/// `GeocodeSuggestion` schema exactly.
class GeocodeSuggestion {
  const GeocodeSuggestion({required this.formatted, required this.latitude, required this.longitude});

  final String formatted;
  final double latitude;
  final double longitude;
}
