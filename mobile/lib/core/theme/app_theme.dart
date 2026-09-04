import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// Sahayog's visual design system.
///
/// Both themes are generated from one [_build] so they can never drift apart:
/// light and dark differ only by the [SahayogColors] set handed in, which is
/// also what lets the theme switch animate as a single cross-fade.
///
/// Type scale (Inter throughout — one family, no mixing):
///   display 32 · headline 28 / 24 · title 20 / 17 / 15
///   body 15 / 14 · caption 12 · button 15 · nav 11.5
/// Weight carries hierarchy alongside size: only headings reach 600–700, so
/// body copy stays at 400 and paragraphs are never bolded wholesale.
abstract class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'Inter';

  /// Retained for existing call sites; prefer [AppRadius] / [AppSpacing].
  static const double radius = AppRadius.md;
  static const EdgeInsets screenPadding = AppSpacing.page;

  static ThemeData get light => _build(SahayogColors.light, Brightness.light);
  static ThemeData get dark => _build(SahayogColors.dark, Brightness.dark);

  /// Inter is optically large at a given point size and needs slightly
  /// negative tracking at display sizes to avoid looking loose.
  static TextTheme _textTheme(SahayogColors c) => TextTheme(
        displaySmall: TextStyle(
            fontSize: 32, height: 1.15, fontWeight: FontWeight.w700, color: c.textPrimary, letterSpacing: -0.8),
        headlineMedium: TextStyle(
            fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, color: c.textPrimary, letterSpacing: -0.6),
        headlineSmall: TextStyle(
            fontSize: 24, height: 1.25, fontWeight: FontWeight.w600, color: c.textPrimary, letterSpacing: -0.4),
        titleLarge: TextStyle(
            fontSize: 20, height: 1.3, fontWeight: FontWeight.w600, color: c.textPrimary, letterSpacing: -0.3),
        titleMedium: TextStyle(
            fontSize: 17, height: 1.35, fontWeight: FontWeight.w600, color: c.textPrimary, letterSpacing: -0.2),
        titleSmall: TextStyle(
            fontSize: 15, height: 1.35, fontWeight: FontWeight.w600, color: c.textPrimary, letterSpacing: -0.1),
        bodyLarge: TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w400, color: c.textPrimary),
        bodyMedium: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w400, color: c.textSecondary),
        bodySmall: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w400, color: c.textMuted),
        labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
        labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textSecondary),
        labelSmall: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: c.textMuted),
      );

  static ThemeData _build(SahayogColors c, Brightness brightness) {
    final text = _textTheme(c);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      extensions: [c],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.primary,
        onPrimary: c.onPrimary,
        secondary: c.coin,
        onSecondary: brightness == Brightness.light ? Colors.white : const Color(0xFF06170E),
        surface: c.surface,
        onSurface: c.textPrimary,
        error: c.error,
        onError: Colors.white,
        outline: c.border,
        surfaceContainerHighest: c.surfaceSubtle,
      ),
      textTheme: text,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          // WidgetStateProperty rather than styleFrom so pressed and disabled
          // are real designed states, not opacity applied to the base fill.
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return c.primary.withValues(alpha: 0.35);
            if (states.contains(WidgetState.pressed)) return c.primaryPressed;
            return c.primary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled) ? c.onPrimary.withValues(alpha: 0.7) : c.onPrimary,
          ),
          overlayColor: WidgetStatePropertyAll(c.onPrimary.withValues(alpha: 0.08)),
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
          elevation: const WidgetStatePropertyAll(0),
          textStyle: WidgetStatePropertyAll(
            TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.1),
          ),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadius.buttonAll)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed) ? c.primarySoft : c.surface,
          ),
          foregroundColor: WidgetStatePropertyAll(c.primary),
          side: WidgetStatePropertyAll(BorderSide(color: c.primary.withValues(alpha: 0.4))),
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
          textStyle: WidgetStatePropertyAll(
            TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.1),
          ),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadius.buttonAll)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primary,
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
        hintStyle: TextStyle(color: c.textMuted, fontWeight: FontWeight.w400, fontSize: 14.5),
        labelStyle: TextStyle(color: c.textSecondary, fontWeight: FontWeight.w500),
        floatingLabelStyle: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
        border: _inputBorder(c.border),
        enabledBorder: _inputBorder(c.border),
        // A 1.5px sage edge is the focus ring; anything heavier reads as an error.
        focusedBorder: _inputBorder(c.primary, width: 1.5),
        errorBorder: _inputBorder(c.error),
        focusedErrorBorder: _inputBorder(c.error, width: 1.5),
        disabledBorder: _inputBorder(c.borderSoft),
        errorStyle: TextStyle(color: c.error, fontSize: 12.5, fontWeight: FontWeight.w500),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.borderSoft)),
      ),
      dividerTheme: DividerThemeData(color: c.borderSoft, thickness: 1, space: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
        titleTextStyle: text.titleMedium,
        contentTextStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.textPrimary,
        contentTextStyle: TextStyle(fontFamily: fontFamily, color: c.background, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surfaceSubtle,
        selectedColor: c.primary,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
        labelStyle: TextStyle(fontFamily: fontFamily, fontSize: 13.5, fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : c.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.primary : c.surfaceSubtle,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.primary : c.border,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.primary : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(c.onPrimary),
        side: BorderSide(color: c.textMuted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.primary : c.textMuted,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.primary,
        thumbColor: c.primary,
        inactiveTrackColor: c.surfaceSubtle,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary, linearTrackColor: c.surfaceSubtle),
      listTileTheme: ListTileThemeData(
        iconColor: c.primary,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        subtitleTextStyle: text.bodySmall,
      ),
      iconTheme: IconThemeData(color: c.textSecondary),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) => OutlineInputBorder(
        borderRadius: AppRadius.inputAll,
        borderSide: BorderSide(color: color, width: width),
      );
}
