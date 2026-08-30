import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// The standard rounded search field used on Categories, the job feed and
/// anywhere else with a live filter.
class SahayogSearchBar extends StatelessWidget {
  const SahayogSearchBar({
    super.key,
    required this.hintText,
    this.controller,
    this.onChanged,
    this.onTrailingTap,
    this.trailingIcon,
  });

  final String hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTrailingTap;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadows.card,
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 14.5, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hintText,
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted, size: 21),
          suffixIcon: trailingIcon == null
              ? null
              : IconButton(
                  onPressed: onTrailingTap,
                  icon: Icon(trailingIcon, color: AppColors.accentBlue, size: 20),
                ),
          border: _border(AppColors.borderSoft),
          enabledBorder: _border(AppColors.borderSoft),
          focusedBorder: _border(AppColors.accentBlue, width: 1.5),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1}) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.pill),
    borderSide: BorderSide(color: color, width: width),
  );
}
