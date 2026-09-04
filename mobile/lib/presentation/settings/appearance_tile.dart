import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/settings/theme_providers.dart';

/// The Light / Dark switch.
///
/// Deliberately one obvious row with a switch rather than a three-way
/// Light/Dark/System selector: this app is aimed at people who are not
/// confident with phones, and "System" is a concept that has to be explained.
/// The stored preference still supports [ThemeMode.system] as a starting
/// value — the switch simply resolves it to whichever concrete mode is
/// showing and flips from there.
class AppearanceTile extends ConsumerWidget {
  const AppearanceTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    // Watched so the row repaints with the theme it just changed.
    ref.watch(themeModeProvider);
    final controller = ref.read(themeModeProvider.notifier);
    // The rendered brightness is the source of truth — it already accounts
    // for ThemeMode.system resolving against the platform.
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      toggled: isDark,
      label: 'Dark mode',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => controller.toggle(isCurrentlyDark: isDark),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(
              children: [
                // The icon swaps with a cross-fade rather than a hard cut, so
                // the row reads as the same control changing state.
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child),
                  ),
                  child: Container(
                    key: ValueKey(isDark),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: c.primarySoft, borderRadius: AppRadius.smAll),
                    child: Icon(
                      isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                      color: c.primary,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Light & Dark Mode', style: Theme.of(context).textTheme.bodyLarge),
                      const SizedBox(height: 1),
                      Text(
                        isDark ? 'Dark appearance is on' : 'Switch to dark appearance',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Switch(
                  value: isDark,
                  onChanged: (_) => controller.toggle(isCurrentlyDark: isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
