import 'package:permission_handler/permission_handler.dart';

/// A thin wrapper over `permission_handler`, mirroring `LocationAccess`'s
/// shape — the only place in the app allowed to touch a permission plugin
/// directly.
///
/// Scoped to reading/opening the OS notification permission. There is no
/// push-notification system in this app yet (no FCM/APNs) — this exists so
/// Settings can show a real, meaningful status now rather than a fake
/// switch tied to nothing, and the same status becomes what gates actually
/// registering for push once that system exists.
class NotificationAccess {
  const NotificationAccess();

  Future<PermissionStatus> checkStatus() => Permission.notification.status;

  Future<PermissionStatus> request() => Permission.notification.request();

  Future<void> openSettings() => openAppSettings();
}
