import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A compact map preview for a job's location, integrated as part of the
/// page rather than presented as a raw technical component.
///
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
    this.height = 170,
    this.onOpenDirections,
  });

  final double latitude;
  final double longitude;
  final String? caption;
  final double height;
  final VoidCallback? onOpenDirections;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
        border: Border.all(color: AppColors.borderSoft),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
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
                        width: 40,
                        height: 40,
                        child: const _MapPin(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const Icon(Icons.near_me_rounded, size: 15, color: AppColors.accentBlue),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      caption!,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                    ),
                  ),
                  if (onOpenDirections != null)
                    TextButton(
                      onPressed: onOpenDirections,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Directions', style: TextStyle(fontSize: 12.5)),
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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.accentBlue,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: AppShadows.card,
      ),
      child: const Icon(Icons.place, color: Colors.white, size: 18),
    );
  }
}
