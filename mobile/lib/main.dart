import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/onboarding/splash_screen.dart';

void main() {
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
    );
  }
}
