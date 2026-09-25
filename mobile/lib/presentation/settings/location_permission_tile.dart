import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';

/// Reports and manages the OS location permission — separate from "My
/// location" on Profile (which sets a provider's actual coordinates once
/// permission is already granted); this is the permission itself.
class LocationPermissionTile extends ConsumerStatefulWidget {
  const LocationPermissionTile({super.key});

  @override
  ConsumerState<LocationPermissionTile> createState() => _LocationPermissionTileState();
}

class _LocationPermissionTileState extends ConsumerState<LocationPermissionTile> {
  LocationPermission? _status;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final status = await ref.read(locationAccessProvider).checkPermission();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _onTap() async {
    final access = ref.read(locationAccessProvider);
    if (_status == LocationPermission.deniedForever) {
      await access.openAppSettings();
    } else {
      await access.requestPermission();
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final allowed = status == LocationPermission.always || status == LocationPermission.whileInUse;
    return SettingsTile(
      icon: Icons.location_on_outlined,
      title: 'Location access',
      subtitle: switch (status) {
        null => 'Checking…',
        LocationPermission.always || LocationPermission.whileInUse => 'Allowed',
        LocationPermission.deniedForever => 'Turned off — tap to open Settings',
        _ => 'Turned off — tap to allow',
      },
      onTap: _onTap,
      trailing: status == null ? null : Switch(value: allowed, onChanged: (_) => _onTap()),
    );
  }
}
