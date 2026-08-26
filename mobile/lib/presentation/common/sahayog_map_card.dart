import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// A compact, non-interactive-by-default map preview for a job's location.
/// Uses flutter_map + OpenStreetMap tiles — no API key required for
/// development. Distance/ETA text is passed in rather than computed here;
/// see location_providers.dart / the backend's Haversine-based
/// GET /jobs/{id}/route for where that number actually comes from.
class SahayogMapCard extends StatelessWidget {
  const SahayogMapCard({
    super.key,
    required this.latitude,
    required this.longitude,
    this.caption,
    this.height = 180,
  });

  final double latitude;
  final double longitude;
  final String? caption;
  final double height;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: height,
            child: IgnorePointer(
              // Non-interactive preview: pan/zoom is disabled since this is
              // a summary card, not the main content of the screen (per
              // the "map should not dominate the screen" design goal).
              child: FlutterMap(
                options: MapOptions(initialCenter: point, initialZoom: 14),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.sahayog.sahayogMobile',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 36,
                        height: 36,
                        child: const Icon(Icons.location_on, color: AppColors.accentBlue, size: 36),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 8),
          Text(caption!, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        ],
      ],
    );
  }
}
