import 'package:sahayog_mobile/core/app_config.dart';

/// The raster tile source every map on screen uses — one place, so tile
/// provider and attribution stay in sync everywhere.
///
/// Geoapify (carto style) when a tile key is configured; otherwise plain
/// OpenStreetMap, so the app keeps working with zero config for anyone who
/// hasn't set GEOAPIFY_API_KEY — see app_config.dart.
String mapTileUrlTemplate() {
  if (!AppConfig.hasGeoapifyKey) {
    return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  }
  return 'https://maps.geoapify.com/v1/tile/carto/{z}/{x}/{y}.png?apiKey=${AppConfig.geoapifyApiKey}';
}

/// The attribution Geoapify's and OpenStreetMap's terms both require on any
/// map built from their tiles.
String mapAttributionText() {
  return AppConfig.hasGeoapifyKey
      ? 'Powered by Geoapify | © OpenStreetMap contributors'
      : '© OpenStreetMap contributors';
}
