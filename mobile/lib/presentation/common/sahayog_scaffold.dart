import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A soft wash behind a primary screen's header.
///
/// Deliberately not applied everywhere — content-heavy pages stay on the flat
/// background so the wash keeps meaning "this is a top-level screen" instead
/// of becoming wallpaper.
class SahayogGradientBackground extends StatelessWidget {
  const SahayogGradientBackground({super.key, required this.child, this.height = 300});

  final Widget child;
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
                colors: context.colors.headerWash,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// A screen scaffold that handles the page ground and the status-bar icon
/// brightness once, rather than in every screen.
class SahayogScaffold extends StatelessWidget {
  const SahayogScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.gradient = false,
    this.backgroundColor,
    this.extendBody = false,
    this.resizeToAvoidBottomInset,
    @Deprecated('Header wash now follows the theme') List<Color>? gradientColors,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final bool gradient;
  final Color? backgroundColor;
  final bool extendBody;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Status bar icons have to flip with the theme or they vanish into it.
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: backgroundColor ?? context.colors.background,
        appBar: appBar,
        extendBody: extendBody,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        bottomNavigationBar: bottomNavigationBar,
        body: gradient ? SahayogGradientBackground(child: body) : body,
      ),
    );
  }
}

/// The standard screen header: a left-aligned title, an optional round back
/// affordance, and trailing actions.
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
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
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

/// A round icon button — back, notifications, settings. 44pt keeps it at a
/// comfortable target even though the glyph itself is small.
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

  /// A small amber dot, for unread notifications.
  final bool badge;
  final Color? background;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      button: true,
      label: semanticLabel,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Material(
          color: background ?? c.surface,
          shape: CircleBorder(side: BorderSide(color: c.borderSoft)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 20, color: iconColor ?? c.textPrimary),
                if (badge)
                  Positioned(
                    top: 11,
                    right: 11,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.coin,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Section title ····· View all" — the lead-in for every rail and list.
class SahayogSectionHeader extends StatelessWidget {
  const SahayogSectionHeader({super.key, required this.title, this.onViewAll, this.actionLabel});

  final String title;
  final VoidCallback? onViewAll;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              // A tight visual treatment is fine; a tight target is not.
              minimumSize: const Size(48, 44),
            ),
            child: Text(
              actionLabel ?? 'View all',
              style: TextStyle(
                color: context.colors.primary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}
