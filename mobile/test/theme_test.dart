import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/settings/appearance_tile.dart';
import 'package:sahayog_mobile/presentation/settings/theme_providers.dart';

/// Relative luminance per WCAG, so contrast is asserted rather than eyeballed.
double _luminance(Color c) {
  double channel(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _harness({required Widget child}) => ProviderScope(
      child: Consumer(
        builder: (context, ref, _) => MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ref.watch(themeModeProvider),
          themeAnimationDuration: const Duration(milliseconds: 320),
          themeAnimationCurve: Curves.easeInOut,
          home: Scaffold(body: Center(child: child)),
        ),
      ),
    );

void main() {
  group('appearance toggle', () {
    testWidgets('flips the app between light and dark', (tester) async {
      await tester.pumpWidget(_harness(child: const AppearanceTile()));
      await tester.pumpAndSettle();

      expect(Theme.of(tester.element(find.byType(AppearanceTile))).brightness, Brightness.light);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(Theme.of(tester.element(find.byType(AppearanceTile))).brightness, Brightness.dark);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
    });

    testWidgets('tapping the whole row toggles, not just the switch', (tester) async {
      await tester.pumpWidget(_harness(child: const AppearanceTile()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Light & Dark Mode'));
      await tester.pumpAndSettle();

      expect(Theme.of(tester.element(find.byType(AppearanceTile))).brightness, Brightness.dark);
    });

    testWidgets('the transition is animated rather than an instant swap', (tester) async {
      await tester.pumpWidget(_harness(child: const AppearanceTile()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      // One frame to rebuild with the new themeMode and start the cross-fade,
      // then advance part-way into it.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));

      final mid = Theme.of(tester.element(find.byType(AppearanceTile))).scaffoldBackgroundColor;
      expect(mid, isNot(SahayogColors.light.background));
      expect(mid, isNot(SahayogColors.dark.background));

      await tester.pumpAndSettle();
    });
  });

  group('token contrast', () {
    test('muted caption text passes WCAG AA in light mode', () {
      const c = SahayogColors.light;
      expect(contrast(c.textMuted, c.background), greaterThanOrEqualTo(4.5));
      expect(contrast(c.textMuted, c.surface), greaterThanOrEqualTo(4.5));
    });

    test('muted caption text passes WCAG AA in dark mode', () {
      const c = SahayogColors.dark;
      expect(contrast(c.textMuted, c.background), greaterThanOrEqualTo(4.5));
      expect(contrast(c.textMuted, c.surface), greaterThanOrEqualTo(4.5));
    });

    test('body and heading text clear AA comfortably in both themes', () {
      for (final c in [SahayogColors.light, SahayogColors.dark]) {
        expect(contrast(c.textPrimary, c.background), greaterThanOrEqualTo(7));
        expect(contrast(c.textSecondary, c.surface), greaterThanOrEqualTo(4.5));
      }
    });

    test('a primary button label is readable on its own fill', () {
      for (final c in [SahayogColors.light, SahayogColors.dark]) {
        expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5));
      }
    });

    test('a filled destructive button label is readable on its own fill', () {
      for (final c in [SahayogColors.light, SahayogColors.dark]) {
        expect(contrast(c.onError, c.error), greaterThanOrEqualTo(4.5));
      }
    });
  });
}
