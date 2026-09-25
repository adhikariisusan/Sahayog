import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';
import 'package:sahayog_mobile/presentation/settings/settings_providers.dart';

/// Reports and manages the OS notification permission — real today even
/// though there's no push system yet in this app (no FCM/APNs): this is
/// what push registration will gate once that exists, so it's honest to
/// show now rather than a switch wired to nothing.
class NotificationPermissionTile extends ConsumerStatefulWidget {
  const NotificationPermissionTile({super.key});

  @override
  ConsumerState<NotificationPermissionTile> createState() => _NotificationPermissionTileState();
}

class _NotificationPermissionTileState extends ConsumerState<NotificationPermissionTile> {
  PermissionStatus? _status;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final status = await ref.read(notificationAccessProvider).checkStatus();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _onTap() async {
    final access = ref.read(notificationAccessProvider);
    if (_status == PermissionStatus.permanentlyDenied) {
      await access.openSettings();
    } else {
      await access.request();
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final allowed = status == PermissionStatus.granted || status == PermissionStatus.provisional;
    return SettingsTile(
      icon: Icons.notifications_outlined,
      title: 'Push notifications',
      subtitle: switch (status) {
        null => 'Checking…',
        PermissionStatus.granted || PermissionStatus.provisional => 'Allowed',
        PermissionStatus.permanentlyDenied => 'Turned off — tap to open Settings',
        _ => 'Turned off — tap to allow',
      },
      onTap: _onTap,
      trailing: status == null ? null : Switch(value: allowed, onChanged: (_) => _onTap()),
    );
  }
}
