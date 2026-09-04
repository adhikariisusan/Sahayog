import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// The atmospheric page ground used behind Home and the request flow: a very
/// soft sky wash at the top fading into the flat canvas colour.
///
/// Deliberately not applied to every screen — content-heavy pages stay on the
/// flat [AppColors.canvas] so the gradient keeps signalling "this is a
/// primary screen" rather than becoming wallpaper.
class SahayogGradientBackground extends StatelessWidget {
  const SahayogGradientBackground({super.key, required this.child, this.colors, this.height = 340});

  final Widget child;
  final List<Color>? colors;

  /// How far down the wash reaches before it has fully resolved to canvas.
  final double height;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors ?? AppColors.skyGradient,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// A screen scaffold with the Sahayog page ground and light status-bar
/// icons handled once, rather than per screen.
class SahayogScaffold extends StatelessWidget {
  const SahayogScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.gradient = false,
    this.gradientColors,
    this.backgroundColor,
    this.extendBody = false,
    this.resizeToAvoidBottomInset,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final bool gradient;
  final List<Color>? gradientColors;
  final Color? backgroundColor;
  final bool extendBody;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: backgroundColor ?? AppColors.canvas,
        appBar: appBar,
        extendBody: extendBody,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        bottomNavigationBar: bottomNavigationBar,
        body: gradient ? SahayogGradientBackground(colors: gradientColors, child: body) : body,
      ),
    );
  }
}

/// Sahayog's standard screen header: a left-aligned title with an optional
/// circular back button and trailing actions. Used instead of a raw [AppBar]
/// so every inner screen gets the same rhythm and the same soft round
/// back affordance seen throughout the reference designs.
class SahayogAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SahayogAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.showBack = true,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && Navigator.of(context).canPop();

    return SafeArea(
      bottom: false,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        alignment: Alignment.center,
        child: Row(
          children: [
            if (canPop) ...[
              SahayogCircleButton(
                icon: Icons.arrow_back_rounded,
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                semanticLabel: 'Back',
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            ...?actions,
          ],
        ),
      ),
    );
  }
}

/// A round, softly-raised icon button — the app's standard treatment for
/// back, notifications, menu and other header affordances. 44pt keeps it at
/// a comfortable touch target even though the glyph itself is small.
class SahayogCircleButton extends StatelessWidget {
  const SahayogCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.semanticLabel,
    this.badge = false,
    this.background,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? semanticLabel;

  /// Draws a small gold dot, for unread notifications.
  final bool badge;
  final Color? background;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Material(
          color: background ?? AppColors.surface,
          shape: const CircleBorder(side: BorderSide(color: AppColors.borderSoft)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 20, color: iconColor ?? AppColors.textPrimary),
                if (badge)
                  const Positioned(
                    top: 11,
                    right: 11,
                    child: CircleAvatar(radius: 3.5, backgroundColor: AppColors.gold),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Section title  ·············  View all" — the standard lead-in for every
/// horizontal rail and list on Home.
class SahayogSectionHeader extends StatelessWidget {
  const SahayogSectionHeader({super.key, required this.title, this.onViewAll, this.actionLabel});

  final String title;
  final VoidCallback? onViewAll;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              // 44pt is Apple's minimum and 48dp is Android's; a tight visual
              // treatment is fine, a tight *target* is not.
              minimumSize: const Size(48, 44),
            ),
            child: Text(
              actionLabel ?? 'View all',
              style: const TextStyle(color: AppColors.accentBlue, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}
