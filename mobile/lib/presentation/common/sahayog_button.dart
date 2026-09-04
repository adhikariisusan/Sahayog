import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';

/// Sahayog's button hierarchy. Exactly four roles, so a screen can never be
/// ambiguous about which action is the important one.
enum SahayogButtonSize {
  /// 52pt — a screen's primary call to action.
  regular,

  /// 44pt — inline actions inside cards and rows, where a full-height block
  /// button would shout over the content it belongs to.
  compact,
}

/// Filled sage. One per screen, wherever possible.
///
/// Renders a real [FilledButton] (styled globally by [AppTheme]) so widget
/// tests looking up `find.widgetWithText(FilledButton, ...)` keep working —
/// this adds the shared busy state and optional icon on top.
class SahayogPrimaryButton extends StatelessWidget {
  const SahayogPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.size = SahayogButtonSize.regular,
    @Deprecated('Use size: SahayogButtonSize.compact') bool compact = false,
  }) : _legacyCompact = compact;

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final SahayogButtonSize size;
  final bool _legacyCompact;

  bool get _isCompact => _legacyCompact || size == SahayogButtonSize.compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: _isCompact ? _compactStyle() : null,
      child: _ButtonBody(label: label, icon: icon, isLoading: isLoading, color: context.colors.onPrimary),
    );
  }
}

/// Outlined sage. The secondary of a pair — never the only action.
class SahayogSecondaryButton extends StatelessWidget {
  const SahayogSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.size = SahayogButtonSize.regular,
    @Deprecated('Use size: SahayogButtonSize.compact') bool compact = false,
  }) : _legacyCompact = compact;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final SahayogButtonSize size;
  final bool _legacyCompact;

  bool get _isCompact => _legacyCompact || size == SahayogButtonSize.compact;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: isLoading ? null : onPressed,
      style: _isCompact ? _compactOutlinedStyle() : null,
      child: _ButtonBody(label: label, icon: icon, isLoading: isLoading, color: context.colors.primary),
    );
  }
}

/// For actions that remove or refuse something: decline, reject, log out.
/// Subtle by default — a destructive action should be findable, not loud.
class SahayogDestructiveButton extends StatelessWidget {
  const SahayogDestructiveButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filled = false,
    this.size = SahayogButtonSize.regular,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Only for a confirmed, irreversible step — not for a first-tap "Decline".
  final bool filled;
  final SahayogButtonSize size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = size == SahayogButtonSize.compact;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: filled ? c.error : c.error.withValues(alpha: 0.06),
        foregroundColor: filled ? Colors.white : c.error,
        side: BorderSide(color: c.error.withValues(alpha: filled ? 1 : 0.35)),
        minimumSize: Size.fromHeight(compact ? 44 : 52),
        padding: EdgeInsets.symmetric(horizontal: compact ? AppSpacing.lg : AppSpacing.xl),
        textStyle: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: compact ? 14 : 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.buttonAll),
      ),
      child: _ButtonBody(
        label: label,
        icon: icon,
        isLoading: false,
        color: filled ? Colors.white : c.error,
      ),
    );
  }
}

/// ButtonStyle.textStyle *replaces* the theme's entry rather than merging, so
/// the family has to be repeated or the label silently falls back to the
/// system font.
ButtonStyle _compactStyle() => FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(44),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 14, fontWeight: FontWeight.w600),
    );

ButtonStyle _compactOutlinedStyle() => OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(44),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 14, fontWeight: FontWeight.w600),
    );

class _ButtonBody extends StatelessWidget {
  const _ButtonBody({required this.label, required this.icon, required this.isLoading, required this.color});

  final String label;
  final IconData? icon;
  final bool isLoading;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return SizedBox(
        height: 18,
        width: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );
    }
    if (icon == null) {
      return Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
