import 'package:flutter/material.dart';

/// Sahayog brand palette, sampled from the logo (shield blue + house gold).
/// Kept as one place so screens never hardcode raw [Color]s.
abstract class AppColors {
  const AppColors._();

  static const Color primaryBlue = Color(0xFF1D3F91);
  static const Color accentBlue = Color(0xFF2F5FE0);
  static const Color gold = Color(0xFFF4A623);

  static const Color textPrimary = Color(0xFF1F2A44);
  static const Color textMuted = Color(0xFF8B93A7);

  static const Color border = Color(0xFFE1E4EA);
  static const Color fieldFill = Color(0xFFF7F8FC);
  static const Color surfaceTint = Color(0xFFEFF3FB);

  static const Color error = Color(0xFFD64545);
}
