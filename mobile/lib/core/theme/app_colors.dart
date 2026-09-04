import 'package:flutter/material.dart';

/// Sahayog brand palette, sampled from the logo (shield blue + house gold).
/// Kept as one place so screens never hardcode raw [Color]s.
///
/// The scale is deliberately narrow: two blues, one gold, two text tones and
/// a small set of surfaces. Anything that needs a new colour almost always
/// wants an existing token at a different opacity instead.
abstract class AppColors {
  const AppColors._();

  // ---- Brand ------------------------------------------------------------
  static const Color primaryBlue = Color(0xFF1D3F91);
  static const Color accentBlue = Color(0xFF2F5FE0);
  static const Color gold = Color(0xFFF4A623);

  // ---- Text -------------------------------------------------------------
  /// Deep navy rather than black — softer on a light-blue ground, and the
  /// reference designs never use true black for body copy.
  static const Color textPrimary = Color(0xFF14203D);
  static const Color textSecondary = Color(0xFF5A6784);

  /// Caption and metadata text. Darkened from #8B93A7, which measured
  /// 3.08:1 on white and failed WCAG AA for normal text (4.5:1); this is
  /// 4.61:1. The app is aimed at people who are not confident with phones,
  /// which overlaps heavily with people who need the contrast.
  static const Color textMuted = Color(0xFF6B7590);

  /// The old muted value, kept for decorative icons and dividers only,
  /// where the 3:1 non-text threshold applies rather than 4.5:1.
  static const Color hairlineIcon = Color(0xFF8B93A7);

  // ---- Surfaces ---------------------------------------------------------
  /// The atmospheric page ground used behind Home and the request flow.
  /// Very low saturation so white cards still read as "floating" on top.
  static const Color canvas = Color(0xFFF4F7FD);
  static const Color surface = Colors.white;
  static const Color surfaceTint = Color(0xFFEDF2FC);
  static const Color fieldFill = Color(0xFFF5F7FC);

  static const Color border = Color(0xFFE4E9F2);
  /// Hairline used on cards sitting on [canvas]; lighter than [border] so
  /// the card edge reads as a soft lift rather than a drawn outline.
  static const Color borderSoft = Color(0xFFEDF1F8);

  // ---- Status -----------------------------------------------------------
  static const Color error = Color(0xFFD64545);
  static const Color success = Color(0xFF2E9E5B);

  // ---- Atmospheric gradient --------------------------------------------
  /// The soft sky wash behind Home headers and onboarding. Kept subtle:
  /// a strong gradient on every screen is what makes an app look cheap.
  static const List<Color> skyGradient = [
    Color(0xFFDCE8FB),
    Color(0xFFEFF4FE),
    canvas,
  ];

  /// Warmer variant used sparingly for the Provider's header, so the two
  /// sides of the marketplace feel materially different on sight.
  static const List<Color> workGradient = [
    Color(0xFFE2ECFC),
    Color(0xFFF2F6FE),
    canvas,
  ];

  /// The saturated brand gradient, for the few surfaces that should read as
  /// solid Sahayog blue: the trust banner, the coin balance card, the
  /// profile avatar. Always pair with white text.
  static const List<Color> brandGradient = [accentBlue, primaryBlue];

  /// A soft blue-tinted panel, used behind illustrations.
  static const List<Color> panelGradient = [Color(0xFFE6EEFC), Color(0xFFF3F7FE)];

  /// Readable gold for text on a gold-tinted ground — the brand [gold]
  /// itself fails contrast at small sizes.
  static const Color goldText = Color(0xFF9A6410);
}
