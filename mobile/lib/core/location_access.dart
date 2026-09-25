import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Why [LocationAccess.getCurrentPosition] couldn't return a position.
///
/// Kept separate from [AppFailure] deliberately: this is a device-capability
/// failure (permission, hardware, timeout), never a server response, so it
/// needs its own UI — in particular [deniedForever] needs an "Open Settings"
/// action an [AppFailure] has no concept of.
enum LocationAccessErrorKind {
  permissionDenied,
  permissionDeniedForever,
  serviceDisabled,
  timeout,
  unknown,
}

class LocationAccessException implements Exception {
  const LocationAccessException(this.kind);

  final LocationAccessErrorKind kind;

  String get message {
    switch (kind) {
      case LocationAccessErrorKind.permissionDenied:
        return 'Location access was declined. Allow it to use your current location.';
      case LocationAccessErrorKind.permissionDeniedForever:
        return 'Location access is turned off for Sahayog. Enable it in Settings to use your current location.';
      case LocationAccessErrorKind.serviceDisabled:
        return 'Location services are turned off on this device.';
      case LocationAccessErrorKind.timeout:
        return 'Could not get a GPS fix in time. Try again, ideally outdoors.';
      case LocationAccessErrorKind.unknown:
        return 'Unable to get your location right now.';
    }
  }
}

/// A thin wrapper over `geolocator` — permission + position in one call, so
/// no screen has to know the two-step "check, then maybe request" dance.
class LocationAccess {
  const LocationAccess();

  Future<LatLng> getCurrentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationAccessException(LocationAccessErrorKind.serviceDisabled);
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationAccessException(LocationAccessErrorKind.permissionDenied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationAccessException(LocationAccessErrorKind.permissionDeniedForever);
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } on LocationServiceDisabledException {
      throw const LocationAccessException(LocationAccessErrorKind.serviceDisabled);
    } on TimeoutException {
      throw const LocationAccessException(LocationAccessErrorKind.timeout);
    } catch (_) {
      throw const LocationAccessException(LocationAccessErrorKind.unknown);
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  /// Reads the current permission without requesting it or fetching a
  /// position — for a settings row that just reports status.
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  Future<LocationPermission> requestPermission() => Geolocator.requestPermission();
}
