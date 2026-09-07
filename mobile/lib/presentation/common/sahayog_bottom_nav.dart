import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

class SahayogNavItem {
  const SahayogNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.showBadge = false,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// Marks the destination as having something the user hasn't seen. Fed
  /// from the server's unread summary, not from local UI state, so it can't
  /// be invented by a rebuild or inherited from a previous account.
  final bool showBadge;
}

/// The bottom navigation bar.
///
/// Labels stay visible on every destination: with five tabs an icon-only bar
/// forces people to decode glyphs, and this app is explicitly aimed at users
/// who are not confident with phones. The active tab is marked by a filled
/// sage pill behind its icon plus a sage label — legible without making the
/// bar taller.
class SahayogBottomNavigation extends StatelessWidget {
  const SahayogBottomNavigation({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onDestinationSelected,
  });

  final List<SahayogNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.borderSoft)),
        boxShadow: AppShadows.card(context),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppSpacing.bottomNavHeight,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(
                    item: items[i],
                    selected: i == currentIndex,
                    onTap: () => onDestinationSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});

  final SahayogNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      button: true,
      selected: selected,
      // The dot is not decoration, so it belongs in the accessible label
      // too — otherwise a screen-reader user has no way to know about it.
      label: item.showBadge ? '${item.label}, has new updates' : item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: 44,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? c.primarySoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 20,
                    color: selected ? c.primary : c.textMuted,
                  ),
                ),
                if (item.showBadge)
                  Positioned(
                    right: 6,
                    top: 1,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.error,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.1,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? c.primary : c.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
