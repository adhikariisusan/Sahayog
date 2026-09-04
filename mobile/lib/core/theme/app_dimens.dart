import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// Spacing scale. Every gap in the app comes from here so vertical rhythm
/// stays on one grid instead of being re-guessed per screen.
abstract class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Horizontal page gutter.
  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: 20);

  /// Height of the floating bottom nav *above* the device's safe-area inset.
  /// Keep in step with `SahayogBottomNavigation`.
  static const double bottomNavHeight = 76;

  /// Bottom padding for scrollables behind the floating nav bar.
  ///
  /// Read per-device: the bar sits inside the safe area, so its real height
  /// is [bottomNavHeight] plus the home-indicator inset — 0 on a flat phone,
  /// ~34pt on a notched one. A fixed constant clips on one and wastes space
  /// on the other.
  static double navBarClearance(BuildContext context) =>
      bottomNavHeight + MediaQuery.paddingOf(context).bottom + md;
}

/// Radius scale. Pills are reserved for filters, statuses, badges and
/// segmented controls — using them everywhere flattens the hierarchy and
/// reads as a template.
abstract class AppRadius {
  const AppRadius._();

  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double button = 14;
  static const double card = 18;
  static const double input = 14;
  static const double pill = 999;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
  static BorderRadius get buttonAll => BorderRadius.circular(button);
  static BorderRadius get cardAll => BorderRadius.circular(card);
  static BorderRadius get inputAll => BorderRadius.circular(input);
}

/// The three surface levels from the design brief.
///
/// Not everything is a floating card: most list rows are [SurfaceLevel.flat]
/// or [SurfaceLevel.subtle] and separate by border alone. Shadow is spent
/// only where elevation communicates real hierarchy — the nav bar, sheets,
/// and the one card a screen wants to lead with.
enum SurfaceLevel { flat, subtle, elevated }

/// A themed surface. Replaces Material's [Card], whose elevation model paints
/// a grey scrim that reads muddy on a tinted ground and near-invisible on a
/// dark one.
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.padding,
    this.radius,
    this.color,
    this.border,
    this.onTap,
    this.level = SurfaceLevel.subtle,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? radius;
  final Color? color;
  final BoxBorder? border;
  final VoidCallback? onTap;
  final SurfaceLevel level;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final borderRadius = BorderRadius.circular(radius ?? AppRadius.card);

    final content = Padding(padding: padding ?? const EdgeInsets.all(AppSpacing.lg), child: child);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? (level == SurfaceLevel.flat ? Colors.transparent : c.surface),
        borderRadius: borderRadius,
        border: border ?? Border.all(color: c.borderSoft),
        boxShadow: switch (level) {
          SurfaceLevel.flat => null,
          SurfaceLevel.subtle => null,
          SurfaceLevel.elevated => [BoxShadow(color: c.shadow, blurRadius: 20, offset: const Offset(0, 6))],
        },
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, borderRadius: borderRadius, child: content),
            ),
    );
  }
}

/// Shadow tokens for the few things that genuinely float.
abstract class AppShadows {
  const AppShadows._();

  static List<BoxShadow> card(BuildContext context) =>
      [BoxShadow(color: context.colors.shadow, blurRadius: 12, offset: const Offset(0, 4))];

  static List<BoxShadow> raised(BuildContext context) =>
      [BoxShadow(color: context.colors.shadow, blurRadius: 24, offset: const Offset(0, 8))];

  static const List<BoxShadow> none = [];
}
