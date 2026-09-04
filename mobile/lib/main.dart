import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/onboarding/splash_screen.dart';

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

class SahayogApp extends StatelessWidget {
  const SahayogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sahayog',
      theme: AppTheme.light,
      home: const SplashScreen(),
      // Several layouts (the home category rails, the segmented filters) are
      // fixed-height by design. Beyond ~1.3x the system font overflows them,
      // so clamp rather than clip: the text still grows, just not unboundedly.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// Shown instead of Flutter's red/grey error box if a widget fails to build.
/// A user should never see a stack trace; they should see something that
/// tells them what to do.
class SahayogCrashFallback extends StatelessWidget {
  const SahayogCrashFallback({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFFF4F7FD),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Something went wrong on this screen.\nPlease go back and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Poppins', fontSize: 14, color: Color(0xFF14203D)),
          ),
        ),
      ),
    );
  }
}
