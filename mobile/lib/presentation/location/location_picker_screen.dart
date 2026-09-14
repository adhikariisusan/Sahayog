import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:sahayog_mobile/core/location_access.dart';
import 'package:sahayog_mobile/core/map_tiles.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/geocode_suggestion.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';

/// What the picker hands back once a location is confirmed.
typedef PickedLocation = ({double latitude, double longitude, String address});

/// No location given yet and GPS hasn't run — Kathmandu, so the map opens
/// somewhere real rather than the middle of the ocean at (0, 0).
const _fallbackCenter = LatLng(27.7172, 85.3240);

/// Search debounce: long enough that a fast typist doesn't fire one request
/// per keystroke, short enough to still feel live.
const _searchDebounce = Duration(milliseconds: 350);

/// Reverse-geocode debounce: fires once dragging settles, not on every
/// frame of the pan gesture.
const _reverseGeocodeDebounce = Duration(milliseconds: 500);

/// The interactive location picker: search, GPS, or drag-to-pin, all
/// resolving to one confirmed `{latitude, longitude, address}`.
///
/// Center-pin pattern — the pin is fixed in the middle of the screen and the
/// map moves under it — rather than tap-to-drop: one gesture (drag) does
/// everything, and there's never a question of "did that tap register".
class LocationPickerScreen extends ConsumerStatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialAddress,
  });

  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialAddress;

  @override
  ConsumerState<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState extends ConsumerState<LocationPickerScreen> {
  final _mapController = MapController();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  late LatLng _center;
  String? _resolvedAddress;
  bool _isResolvingAddress = false;
  bool _isLocating = false;
  String? _bannerError;

  List<GeocodeSuggestion> _suggestions = [];
  bool _isSearching = false;

  Timer? _reverseDebounceTimer;
  Timer? _searchDebounceTimer;

  /// Bumped on every reverse-geocode/search request so a slow, older
  /// response can never overwrite what a newer one already resolved.
  int _reverseGeneration = 0;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _center =
        (widget.initialLatitude != null && widget.initialLongitude != null)
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : _fallbackCenter;
    _resolvedAddress = widget.initialAddress;
    if (_resolvedAddress == null) {
      // No starting address to show — resolve one immediately rather than
      // leaving the panel blank until the user first drags the map.
      _reverseGeocode(_center);
    }
    _searchFocusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reverseDebounceTimer?.cancel();
    _searchDebounceTimer?.cancel();
    _mapController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onCameraMoved(MapCamera camera, bool hasGesture) {
    _center = camera.center;
    if (!hasGesture) return;
    // A drag in progress invalidates any address resolving for where the
    // pin used to be.
    setState(() {
      _resolvedAddress = null;
      _bannerError = null;
    });
    _reverseDebounceTimer?.cancel();
    _reverseDebounceTimer = Timer(
      _reverseGeocodeDebounce,
      () => _reverseGeocode(_center),
    );
  }

  Future<void> _reverseGeocode(LatLng point) async {
    final generation = ++_reverseGeneration;
    setState(() => _isResolvingAddress = true);
    try {
      final result = await ref
          .read(geocodingRepositoryProvider)
          .reverseGeocode(latitude: point.latitude, longitude: point.longitude);
      if (!mounted || generation != _reverseGeneration) return;
      setState(() {
        _resolvedAddress = result.formatted;
        _isResolvingAddress = false;
      });
    } catch (error) {
      if (!mounted || generation != _reverseGeneration) return;
      // Not fatal — Confirm still works from the coordinate alone (see
      // _confirm's fallback label). This only means the friendly address
      // text couldn't be resolved this time.
      setState(() => _isResolvingAddress = false);
    }
  }

  void _onSearchChanged(String query) {
    _searchDebounceTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _suggestions = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _searchDebounceTimer = Timer(
      _searchDebounce,
      () => _runSearch(query.trim()),
    );
  }

  Future<void> _runSearch(String query) async {
    final generation = ++_searchGeneration;
    try {
      final results = await ref
          .read(geocodingRepositoryProvider)
          .search(
            query,
            nearLatitude: _center.latitude,
            nearLongitude: _center.longitude,
          );
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _suggestions = results;
        _isSearching = false;
      });
    } catch (error) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _suggestions = [];
        _isSearching = false;
        _bannerError = error is AppFailure
            ? error.message
            : 'Unable to search right now.';
      });
    }
  }

  void _selectSuggestion(GeocodeSuggestion suggestion) {
    _searchDebounceTimer?.cancel();
    _reverseDebounceTimer?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    final point = LatLng(suggestion.latitude, suggestion.longitude);
    _center = point;
    _mapController.move(point, 16);
    setState(() {
      _suggestions = [];
      _resolvedAddress = suggestion.formatted;
      _isResolvingAddress = false;
      _bannerError = null;
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isLocating = true;
      _bannerError = null;
    });
    try {
      final point = await ref.read(locationAccessProvider).getCurrentPosition();
      if (!mounted) return;
      _center = point;
      _mapController.move(point, 16);
      setState(() => _isLocating = false);
      await _reverseGeocode(point);
    } on LocationAccessException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _bannerError = error.message;
      });
      if (error.kind == LocationAccessErrorKind.permissionDeniedForever &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            action: SnackBarAction(
              label: 'Open Settings',
              onPressed: () =>
                  ref.read(locationAccessProvider).openAppSettings(),
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _bannerError = 'Unable to get your location right now.';
      });
    }
  }

  void _confirm() {
    final address =
        _resolvedAddress ??
        '${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}';
    Navigator.of(context).pop<PickedLocation>((
      latitude: _center.latitude,
      longitude: _center.longitude,
      address: address,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SahayogScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Set location'),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: 15,
                      onPositionChanged: _onCameraMoved,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: mapTileUrlTemplate(),
                        userAgentPackageName: 'com.sahayog.sahayogMobile',
                      ),
                      RichAttributionWidget(
                        alignment: AttributionAlignment.bottomLeft,
                        attributions: [
                          TextSourceAttribution(mapAttributionText()),
                        ],
                      ),
                    ],
                  ),
                  // The fixed center pin — the map moves under it, not
                  // the other way around.
                  IgnorePointer(
                    child: Center(
                      child: Padding(
                        // Pin's point (not its center) should sit on the
                        // true map center, so it hangs above by half its
                        // own height.
                        padding: const EdgeInsets.only(bottom: 34),
                        child: Icon(
                          Icons.location_pin,
                          color: c.primary,
                          size: 44,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: AppSpacing.md,
                    left: AppSpacing.page.left,
                    right: AppSpacing.page.left,
                    child: _SearchArea(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      onChanged: _onSearchChanged,
                      isSearching: _isSearching,
                      suggestions: _suggestions,
                      onSelect: _selectSuggestion,
                    ),
                  ),
                  Positioned(
                    right: AppSpacing.page.left,
                    bottom: AppSpacing.lg,
                    child: _CurrentLocationButton(
                      isLocating: _isLocating,
                      onPressed: _useCurrentLocation,
                    ),
                  ),
                ],
              ),
            ),
            _ConfirmPanel(
              address: _resolvedAddress,
              isResolving: _isResolvingAddress,
              errorMessage: _bannerError,
              onConfirm: _confirm,
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchArea extends StatelessWidget {
  const _SearchArea({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.isSearching,
    required this.suggestions,
    required this.onSelect,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final bool isSearching;
  final List<GeocodeSuggestion> suggestions;
  final ValueChanged<GeocodeSuggestion> onSelect;

  @override
  Widget build(BuildContext context) {
    final showDropdown =
        focusNode.hasFocus &&
        (isSearching ||
            suggestions.isNotEmpty ||
            controller.text.trim().isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          borderRadius: AppRadius.inputAll,
          elevation: 2,
          shadowColor: Colors.black26,
          child: SahayogSearchBar(
            hintText: 'Search for an address',
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            trailingIcon: controller.text.isEmpty ? null : Icons.close_rounded,
            onTrailingTap: () => onChanged(''),
          ),
        ),
        if (showDropdown)
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.sm),
            constraints: const BoxConstraints(maxHeight: 260),
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: context.colors.borderSoft),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: isSearching
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Center(
                      child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : suggestions.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'No matching addresses.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    itemCount: suggestions.length,
                    separatorBuilder: (context, index) =>
                        Divider(height: 1, color: context.colors.borderSoft),
                    itemBuilder: (context, index) {
                      final suggestion = suggestions[index];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.place_outlined,
                          color: context.colors.primary,
                          size: 20,
                        ),
                        title: Text(
                          suggestion.formatted,
                          style: Theme.of(context).textTheme.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => onSelect(suggestion),
                      );
                    },
                  ),
          ),
      ],
    );
  }
}

class _CurrentLocationButton extends StatelessWidget {
  const _CurrentLocationButton({
    required this.isLocating,
    required this.onPressed,
  });

  final bool isLocating;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: isLocating ? null : onPressed,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: isLocating
              ? SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                )
              : Icon(Icons.my_location_rounded, color: c.primary, size: 22),
        ),
      ),
    );
  }
}

class _ConfirmPanel extends StatelessWidget {
  const _ConfirmPanel({
    required this.address,
    required this.isResolving,
    required this.errorMessage,
    required this.onConfirm,
  });

  final String? address;
  final bool isResolving;
  final String? errorMessage;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;

    return Container(
      padding: AppSpacing.page.copyWith(
        top: AppSpacing.lg,
        bottom: AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.borderSoft)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (errorMessage != null) ...[
              Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 16, color: c.error),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.error,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.place_rounded, size: 18, color: c.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: isResolving
                      ? Text(
                          'Finding this address…',
                          style: theme.textTheme.bodyMedium,
                        )
                      : Text(
                          address ?? 'Drag the map to choose a spot',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SahayogPrimaryButton(
              label: 'Confirm location',
              onPressed: onConfirm,
            ),
          ],
        ),
      ),
    );
  }
}
