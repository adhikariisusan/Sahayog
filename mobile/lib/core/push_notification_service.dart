import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

/// Required by `firebase_messaging` for background/terminated delivery to
/// work at all — top-level (not a class method) and `@pragma('vm:entry-point')`
/// so the engine can find it in a separate isolate when the app isn't
/// running. Deliberately empty: the backend only ever sends a message with
/// a `notification` payload (never data-only), and FCM itself already
/// shows the system notification for that automatically when the app is
/// backgrounded or terminated — this handler exists only to satisfy the
/// plugin's registration requirement, not to do any work of its own.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Real push notifications — the OS delivers Sahayog's pushes even with the
/// app fully closed or the phone locked, unlike the REST-only notification
/// fetch this app relied on before. See app/services/push_service.py on
/// the backend for the other half.
///
/// Android: works out of the box (the Firebase project's
/// `google-services.json` is already in the repo, from Google Sign-In).
/// iOS: every line of code/config here is in place, but actual delivery
/// additionally needs an APNs key uploaded to the Firebase console — that
/// step needs an Apple Developer account and can't be done from here (see
/// progress-tracker.md).
class PushNotificationService {
  const PushNotificationService();

  Future<void> initialize(WidgetRef ref) async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Never fatal: an unconfigured/unavailable push transport (most
    // commonly iOS before its APNs key is uploaded) must not block the app
    // from starting.
    try {
      await FirebaseMessaging.instance.requestPermission();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _registerIfLoggedIn(ref, token);

      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        _registerIfLoggedIn(ref, newToken);
      });

      // The OS already shows nothing for a foreground message (no system
      // banner while the app is open, by design on both platforms) — this
      // is what makes the in-app badges catch up immediately instead of
      // waiting for the next manual refresh.
      FirebaseMessaging.onMessage.listen((_) => refreshDataProviders(ref.container));
    } catch (_) {
      // Deliberately swallowed — see the class docstring.
    }
  }

  /// Call after any successful login/register/Google sign-in — covers the
  /// case where the app was already running (and initialize() already ran)
  /// before the user signed in this session.
  Future<void> registerCurrentToken(WidgetRef ref) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _registerIfLoggedIn(ref, token);
    } catch (_) {
      // Best-effort, same reasoning as initialize().
    }
  }

  /// Call on logout/account deletion, before the auth token itself is
  /// cleared — otherwise this device keeps receiving this account's pushes
  /// until someone else logs in and reassigns the same token.
  Future<void> unregisterCurrentToken(WidgetRef ref) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await ref.read(userRepositoryProvider).unregisterDeviceToken(token);
    } catch (_) {
      // Best-effort — a failed unregister just means this token keeps
      // pointing at the outgoing account until it's next overwritten by
      // whoever logs in on this device, which register already handles.
    }
  }

  Future<void> _registerIfLoggedIn(WidgetRef ref, String fcmToken) async {
    final authToken = await ref.read(tokenStorageProvider).read();
    if (authToken == null) return;
    try {
      await ref.read(userRepositoryProvider).registerDeviceToken(
            token: fcmToken,
            platform: Platform.isIOS ? 'IOS' : 'ANDROID',
          );
    } catch (_) {
      // Best-effort — see the class docstring.
    }
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  return const PushNotificationService();
});
