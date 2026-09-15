import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:sahayog_mobile/core/map_tiles.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A compact map preview, integrated as part of the page rather than
/// presented as a raw technical component.
///
/// Uses flutter_map + Geoapify tiles when GEOAPIFY_API_KEY is configured,
/// falling back to plain OpenStreetMap otherwise (see core/map_tiles.dart)
/// — no key needed for development. Distance/ETA text is passed in rather
/// than computed here; see the backend's Haversine-based
/// `GET /jobs/{id}/route`.
class SahayogMapCard extends StatelessWidget {
  const SahayogMapCard({
    super.key,
    required this.latitude,
    required this.longitude,
    this.caption,
    this.height = 160,
    this.onOpenDirections,
  });

  final double latitude;
  final double longitude;
  final String? caption;
  final double height;
  final VoidCallback? onOpenDirections;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final point = LatLng(latitude, longitude);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: c.borderSoft),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  // A summary card, not the main content of the screen — so
                  // pan/zoom stays off and the map never steals a scroll.
                  child: FlutterMap(
                    options: MapOptions(initialCenter: point, initialZoom: 14),
                    children: [
                      TileLayer(
                        urlTemplate: mapTileUrlTemplate(),
                        userAgentPackageName: 'com.sahayog.sahayogMobile',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(point: point, width: 40, height: 40, child: const _MapPin()),
                        ],
                      ),
                      RichAttributionWidget(
                        alignment: AttributionAlignment.bottomLeft,
                        attributions: [TextSourceAttribution(mapAttributionText())],
                      ),
                    ],
                  ),
                ),
                // OSM tiles are light-only; a soft scrim stops the map
                // glaring out of an otherwise dark screen.
                if (isDark)
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: c.background.withValues(alpha: 0.28)),
                    ),
                  ),
              ],
            ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Icon(Icons.near_me_rounded, size: 15, color: c.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(caption!, style: Theme.of(context).textTheme.bodySmall, maxLines: 2),
                  ),
                  if (onOpenDirections != null)
                    TextButton(
                      onPressed: onOpenDirections,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        minimumSize: const Size(48, 44),
                      ),
                      child: const Text('Directions', style: TextStyle(fontSize: 13)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.primary,
        shape: BoxShape.circle,
        border: Border.all(color: c.surface, width: 3),
        boxShadow: AppShadows.card(context),
      ),
      child: Icon(Icons.place, color: c.onPrimary, size: 18),
    );
  }
}
