import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// Sahayog's primary call-to-action. Renders a real [FilledButton] (styled
/// globally by `AppTheme.light`) so widget tests that look up
/// `find.widgetWithText(FilledButton, ...)` keep working unchanged — this
/// only adds the shared busy-spinner and optional icon on top.
class SahayogPrimaryButton extends StatelessWidget {
  const SahayogPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  /// Shrinks the button to a 44pt inline control, for use inside cards and
  /// rows where a full 52pt block button would overpower the content.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: compact
          ? FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              // ButtonStyle.textStyle replaces the theme's entry outright
              // rather than merging with it, so the family must be repeated
              // here or the label silently falls back to the system font.
              textStyle: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            )
          : null,
      child: isLoading
          ? const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : icon == null
              ? Text(label)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Text(label),
                  ],
                ),
    );
  }
}

/// The quieter counterpart to [SahayogPrimaryButton]: white fill, blue
/// outline, blue label. Used for the secondary action in a pair.
class SahayogSecondaryButton extends StatelessWidget {
  const SahayogSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: compact
          ? OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              textStyle: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            )
          : null,
      child: icon == null
          ? Text(label)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: AppSpacing.sm),
                Text(label),
              ],
            ),
    );
  }
}
