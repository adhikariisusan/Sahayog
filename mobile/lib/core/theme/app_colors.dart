import 'package:flutter/material.dart';

/// The raw Sahayog palette.
///
/// These are *values*, not decisions. Screens must never reference this class
/// directly — they read semantic tokens from [SahayogColors] via
/// `context.colors`, which resolve differently in light and dark. Keeping the
/// raw ramp here means the two themes are built from one source of truth.
abstract class AppPalette {
  const AppPalette._();

  // ---- Sage, the brand ---------------------------------------------------
  static const Color sage = Color(0xFF3F7D5A);
  static const Color sagePressed = Color(0xFF2F6849);
  static const Color forest = Color(0xFF24513A);
  static const Color deepForest = Color(0xFF173A2A);
  static const Color lightSage = Color(0xFFDCEFE4);
  static const Color veryLightSage = Color(0xFFEEF7F1);
  static const Color mint = Color(0xFFBFE3CF);

  /// Brighter sage for dark surfaces — #3F7D5A is too dim to read as the
  /// primary action against a near-black green ground.
  static const Color sageDark = Color(0xFF62B982);
  static const Color sageDarkBright = Color(0xFF7BD39A);
  static const Color sageDarkSoft = Color(0xFFA7DDB8);

  // ---- Semantic accents, used sparingly ----------------------------------
  static const Color amber = Color(0xFFF2A93B);
  static const Color blue = Color(0xFF4B83D4);
  static const Color purple = Color(0xFF8067C8);
  static const Color red = Color(0xFFD95C5C);
  static const Color teal = Color(0xFF2A9D8F);

  // ---- Light neutrals ----------------------------------------------------
  static const Color lightBackground = Color(0xFFF4F8F5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEDF5EF);
  static const Color lightSurfaceAlt2 = Color(0xFFE4F0E7);
  static const Color lightTextPrimary = Color(0xFF17231C);
  static const Color lightTextSecondary = Color(0xFF4F6256);
  /// Darkened from the brief's #6B7C71, which measured 4.13:1 on
  /// [lightBackground] and 4.42:1 on white — both below the 4.5:1 WCAG AA
  /// bar the same brief requires for body text. This is 4.91:1 / 5.26:1 and
  /// still reads clearly as the quietest tier.
  static const Color lightTextMuted = Color(0xFF5F7065);
  static const Color lightBorder = Color(0xFFD7E4DA);
  static const Color lightPrimarySoft = Color(0xFFE0F0E5);

  // ---- Dark neutrals -----------------------------------------------------
  static const Color darkBackground = Color(0xFF08130E);
  static const Color darkSurface = Color(0xFF0E1D15);
  static const Color darkSurfaceAlt = Color(0xFF14281D);
  static const Color darkSurfaceElevated = Color(0xFF193322);
  static const Color darkBorder = Color(0xFF274635);
  static const Color darkTextPrimary = Color(0xFFF2F8F4);
  static const Color darkTextSecondary = Color(0xFFB7C9BE);
  static const Color darkTextMuted = Color(0xFF8EA397);
}

/// The semantic colour tokens every screen reads, resolved per theme.
///
/// Registered as a [ThemeExtension] rather than a set of statics so that a
/// single `MaterialApp.themeMode` change repaints the whole app — and so the
/// switch can be *animated*, since Flutter lerps theme extensions between
/// two ThemeData objects for free.
@immutable
class SahayogColors extends ThemeExtension<SahayogColors> {
  const SahayogColors({
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.surfaceElevated,
    required this.primary,
    required this.primaryPressed,
    required this.primarySoft,
    required this.onPrimary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.borderSoft,
    required this.success,
    required this.warning,
    required this.error,
    required this.onError,
    required this.info,
    required this.coin,
    required this.coinText,
    required this.verified,
    required this.premium,
    required this.categoryTerracotta,
    required this.categoryRose,
    required this.shadow,
    required this.headerWash,
    required this.brandGradient,
  });

  /// The page ground. Never white — a faint sage tint is what makes white
  /// cards read as surfaces sitting on something.
  final Color background;

  /// Default card / sheet fill.
  final Color surface;

  /// Quieter fill for inputs, chips and inset rows.
  final Color surfaceSubtle;

  /// A step above [surface], for things that genuinely float.
  final Color surfaceElevated;

  final Color primary;
  final Color primaryPressed;

  /// Tinted primary ground for selected chips, icon tiles and soft badges.
  final Color primarySoft;
  final Color onPrimary;

  final Color textPrimary;
  final Color textSecondary;

  /// Captions and metadata. Held to WCAG AA against [background] in both
  /// themes — this is the token that most often fails an audit.
  final Color textMuted;

  final Color border;
  final Color borderSoft;

  final Color success;
  final Color warning;
  final Color error;

  /// Text/icon color on a filled [error] surface — needed because, like
  /// [primary], [error] flips from dark (light mode) to light (dark mode),
  /// so a single hardcoded white would fail contrast in dark mode.
  final Color onError;
  final Color info;

  /// Sahayog Coins and earnings. Amber, never the brand green — money and
  /// brand should not be the same signal.
  final Color coin;
  final Color coinText;

  final Color verified;
  final Color premium;

  /// Two additions to the small `info`/`coin`/`verified`/`premium` accent
  /// set, used only for category tagging (see
  /// presentation/common/category_icons.dart) — the two hues neither of
  /// those four already cover, so a grid of a dozen-plus categories reads
  /// as more than one repeated tint.
  final Color categoryTerracotta;
  final Color categoryRose;

  final Color shadow;

  /// The soft wash behind primary screen headers.
  final List<Color> headerWash;
  final List<Color> brandGradient;

  static const light = SahayogColors(
    background: AppPalette.lightBackground,
    surface: AppPalette.lightSurface,
    surfaceSubtle: AppPalette.lightSurfaceAlt,
    surfaceElevated: AppPalette.lightSurface,
    primary: AppPalette.sage,
    primaryPressed: AppPalette.sagePressed,
    primarySoft: AppPalette.lightPrimarySoft,
    onPrimary: Colors.white,
    textPrimary: AppPalette.lightTextPrimary,
    textSecondary: AppPalette.lightTextSecondary,
    textMuted: AppPalette.lightTextMuted,
    border: AppPalette.lightBorder,
    borderSoft: Color(0xFFE6EFE9),
    success: AppPalette.sage,
    warning: Color(0xFFB4700E),
    error: Color(0xFFC0453F),
    onError: Colors.white,
    info: Color(0xFF3B6CB0),
    coin: AppPalette.amber,
    coinText: Color(0xFF8A5A08),
    verified: AppPalette.teal,
    premium: AppPalette.purple,
    categoryTerracotta: Color(0xFFC97B5A),
    categoryRose: Color(0xFFD97AA0),
    shadow: Color(0x0F17231C),
    headerWash: [Color(0xFFE4F0E7), Color(0xFFF0F7F2), AppPalette.lightBackground],
    brandGradient: [AppPalette.sage, AppPalette.forest],
  );

  /// Designed independently rather than inverted: the greens brighten, the
  /// neutrals gain a green cast, and borders do the separating work that
  /// shadows do in light mode (shadows are close to invisible on #08130E).
  static const dark = SahayogColors(
    background: AppPalette.darkBackground,
    surface: AppPalette.darkSurface,
    surfaceSubtle: AppPalette.darkSurfaceAlt,
    surfaceElevated: AppPalette.darkSurfaceElevated,
    primary: AppPalette.sageDark,
    primaryPressed: AppPalette.sageDarkBright,
    primarySoft: Color(0xFF17301F),
    onPrimary: Color(0xFF06170E),
    textPrimary: AppPalette.darkTextPrimary,
    textSecondary: AppPalette.darkTextSecondary,
    textMuted: AppPalette.darkTextMuted,
    border: AppPalette.darkBorder,
    borderSoft: Color(0xFF1D3527),
    success: AppPalette.sageDark,
    warning: Color(0xFFE0A44A),
    error: Color(0xFFE87B7B),
    onError: Color(0xFF06170E),
    info: Color(0xFF7BA7E8),
    coin: AppPalette.amber,
    coinText: Color(0xFFF2C578),
    verified: Color(0xFF4FBFB0),
    premium: Color(0xFFA391DC),
    categoryTerracotta: Color(0xFFE0967A),
    categoryRose: Color(0xFFE8A0BC),
    shadow: Color(0x66000000),
    headerWash: [Color(0xFF11241A), Color(0xFF0B1912), AppPalette.darkBackground],
    brandGradient: [AppPalette.sage, AppPalette.deepForest],
  );

  @override
  SahayogColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceSubtle,
    Color? surfaceElevated,
    Color? primary,
    Color? primaryPressed,
    Color? primarySoft,
    Color? onPrimary,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? borderSoft,
    Color? success,
    Color? warning,
    Color? error,
    Color? onError,
    Color? info,
    Color? coin,
    Color? coinText,
    Color? verified,
    Color? premium,
    Color? categoryTerracotta,
    Color? categoryRose,
    Color? shadow,
    List<Color>? headerWash,
    List<Color>? brandGradient,
  }) {
    return SahayogColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primary: primary ?? this.primary,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      borderSoft: borderSoft ?? this.borderSoft,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      info: info ?? this.info,
      coin: coin ?? this.coin,
      coinText: coinText ?? this.coinText,
      verified: verified ?? this.verified,
      premium: premium ?? this.premium,
      categoryTerracotta: categoryTerracotta ?? this.categoryTerracotta,
      categoryRose: categoryRose ?? this.categoryRose,
      shadow: shadow ?? this.shadow,
      headerWash: headerWash ?? this.headerWash,
      brandGradient: brandGradient ?? this.brandGradient,
    );
  }

  /// Lerping every token is what makes the light/dark switch animate as one
  /// smooth cross-fade instead of a hard rebuild.
  @override
  SahayogColors lerp(ThemeExtension<SahayogColors>? other, double t) {
    if (other is! SahayogColors) return this;
    List<Color> lerpList(List<Color> a, List<Color> b) => [
          for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!,
        ];
    return SahayogColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryPressed: Color.lerp(primaryPressed, other.primaryPressed, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSoft: Color.lerp(borderSoft, other.borderSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      info: Color.lerp(info, other.info, t)!,
      coin: Color.lerp(coin, other.coin, t)!,
      coinText: Color.lerp(coinText, other.coinText, t)!,
      verified: Color.lerp(verified, other.verified, t)!,
      premium: Color.lerp(premium, other.premium, t)!,
      categoryTerracotta: Color.lerp(categoryTerracotta, other.categoryTerracotta, t)!,
      categoryRose: Color.lerp(categoryRose, other.categoryRose, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      headerWash: lerpList(headerWash, other.headerWash),
      brandGradient: lerpList(brandGradient, other.brandGradient),
    );
  }
}

/// `context.colors.primary` — the only way a screen should reach a colour.
extension SahayogColorsX on BuildContext {
  SahayogColors get colors =>
      Theme.of(this).extension<SahayogColors>() ?? SahayogColors.light;
}
