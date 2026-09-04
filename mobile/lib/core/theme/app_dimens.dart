import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// Spacing, radius and elevation scales.
///
/// Every gap in the app should come from [AppSpacing] and every rounded
/// corner from [AppRadius], so spacing stays on a rhythm instead of being
/// re-guessed per screen. Shadows live here too — the reference designs get
/// their "floating" feel from wide, very low-opacity shadows rather than
/// Material's default tight dark ones.
abstract class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double xxxl = 40;

  /// Horizontal page gutter. Slightly tighter than the old 24 so cards get
  /// more width on small phones without feeling cramped.
  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: 20);

  /// Height of the floating bottom nav *above* the device's safe-area inset,
  /// measured from `SahayogBottomNavigation`:
  ///   12 outer bottom padding
  /// + 16 container padding (8 top + 8 bottom)
  /// + 56 item (12 padding + 28 icon block + 4 gap + 12 label)
  /// Keep in step with that widget — a wrong value here clips list content.
  static const double bottomNavHeight = 84;

  /// Bottom padding for scrollables sitting behind the floating nav bar, so
  /// the last card is never trapped underneath it.
  ///
  /// Must be read per-device: the bar sits inside the safe area, so its real
  /// height is [bottomNavHeight] plus the home indicator / gesture bar inset,
  /// which is 0 on a flat-bottomed phone and ~34pt on a notched one. A fixed
  /// constant is wrong in both directions — it clips on notched devices and
  /// wastes space on the rest.
  static double navBarClearance(BuildContext context) =>
      bottomNavHeight + MediaQuery.paddingOf(context).bottom + md;
}

abstract class AppRadius {
  const AppRadius._();

  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double pill = 999;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
}

abstract class AppShadows {
  const AppShadows._();

  /// Default card lift — wide and faint, tinted navy rather than black so
  /// it sits naturally on the blue canvas.
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0D14203D), blurRadius: 12, offset: Offset(0, 4)),
  ];

  /// For elements that should read as clearly above the page: the floating
  /// bottom nav, bottom sheets, the home search card.
  static const List<BoxShadow> raised = [
    BoxShadow(color: Color(0x1414203D), blurRadius: 28, offset: Offset(0, 10)),
  ];

  static const List<BoxShadow> none = [];
}

/// A white card surface with the standard Sahayog lift. Used instead of
/// Material's [Card] wherever the design calls for a soft floating panel on
/// the blue canvas — [Card]'s elevation model paints a grey scrim that reads
/// as muddy against [AppColors.canvas].
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.padding,
    this.radius,
    this.color,
    this.shadows,
    this.border,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? radius;
  final Color? color;
  final List<BoxShadow>? shadows;
  final BoxBorder? border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius ?? AppRadius.lg);

    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
      child: child,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: borderRadius,
        boxShadow: shadows ?? AppShadows.card,
        border: border ?? Border.all(color: AppColors.borderSoft),
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: borderRadius,
                child: content,
              ),
            ),
    );
  }
}
