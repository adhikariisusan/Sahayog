import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/push_notification_service.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/onboarding/splash_screen.dart';
import 'package:sahayog_mobile/presentation/settings/theme_providers.dart';

void main() {
  // Anything that escapes a build method should render as our own message,
  // not Flutter's grey box, and should still be visible in the log.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (kReleaseMode) debugPrint('Unhandled Flutter error: ${details.exception}');
  };
  ErrorWidget.builder = (details) => const SahayogCrashFallback();

  runApp(const ProviderScope(child: SahayogApp()));
}

class SahayogApp extends ConsumerStatefulWidget {
  const SahayogApp({super.key});

  @override
  ConsumerState<SahayogApp> createState() => _SahayogAppState();
}

class _SahayogAppState extends ConsumerState<SahayogApp> {
  // Nothing was polling while the app sat in the background, so whatever a
  // screen last fetched could already be stale — a new bid, a message, a
  // notification, all silently missed. Refreshing every data provider the
  // moment the app is visible again is the same fix already used for
  // login/logout (see refreshDataProviders), just fired on a different
  // trigger. `AppLifecycleListener` over `WidgetsBindingObserver`: no manual
  // add/removeObserver bookkeeping, just a callback and a dispose() call.
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: () => refreshDataProviders(ref.container));
    _initializePush();
  }

  Future<void> _initializePush() async {
    // Never fatal — a device/config that can't do Firebase (no
    // google-services.json in a stripped-down build, an unreachable
    // Firebase backend, an iOS build before its APNs key exists) must not
    // block the app from starting. See PushNotificationService's docstring.
    try {
      await Firebase.initializeApp();
      await ref.read(pushNotificationServiceProvider).initialize(ref);
    } catch (_) {
      // Deliberately swallowed.
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sahayog',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      // MaterialApp cross-fades between the two ThemeData objects, and every
      // SahayogColors token lerps with it — so switching appearance animates
      // surfaces, text, borders and navigation together rather than snapping.
      themeAnimationDuration: const Duration(milliseconds: 320),
      themeAnimationCurve: Curves.easeInOut,
      home: const SplashScreen(),
      // Several layouts (the home rails, the segmented filters) are
      // fixed-height by design. Beyond ~1.3x the system font overflows them,
      // so clamp rather than clip: text still grows, just not unboundedly.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// Shown instead of Flutter's red/grey error box if a widget fails to build.
/// A user should never see a stack trace; they should see what to do next.
class SahayogCrashFallback extends StatelessWidget {
  const SahayogCrashFallback({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFFF4F8F5),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Something went wrong on this screen.\nPlease go back and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: Color(0xFF17231C)),
          ),
        ),
      ),
    );
  }
}
