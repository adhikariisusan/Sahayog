import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A compact pill filter.
///
/// Replaces both Material's [SegmentedButton] (too tall and heavy under a
/// header) and the "four giant buttons" dashboard pattern. Scrolls
/// horizontally so labels never truncate on a narrow phone.
class SahayogSegmentedTabs extends StatelessWidget {
  const SahayogSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.counts,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// An optional count badge per tab (e.g. how many requests sit in that
  /// group) — same length as [labels] when provided. Null for every
  /// existing caller that has nothing to count.
  final List<int>? counts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: labels.length,
        separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final selected = index == selectedIndex;
          return Semantics(
            button: true,
            selected: selected,
            child: InkWell(
              onTap: () => onSelected(index),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                decoration: BoxDecoration(
                  color: selected ? c.primary : c.surface,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: selected ? c.primary : c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      labels[index],
                      style: TextStyle(
                        color: selected ? c.onPrimary : c.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (counts != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: selected ? c.onPrimary.withValues(alpha: 0.2) : c.surfaceSubtle,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '${counts![index]}',
                          style: TextStyle(
                            color: selected ? c.onPrimary : c.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The stepped progress rail at the top of the guided request flow:
/// ●━━━●━━━○━━━○ — filled dots for completed steps, a wider bar for the
/// current one.
class SahayogStepProgress extends StatelessWidget {
  const SahayogStepProgress({super.key, required this.stepCount, required this.currentStep});

  final int stepCount;

  /// Zero-based.
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      label: 'Step ${currentStep + 1} of $stepCount',
      child: Row(
        children: [
          for (var i = 0; i < stepCount; i++) ...[
            Expanded(
              flex: i == currentStep ? 2 : 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                height: 6,
                decoration: BoxDecoration(
                  color: i <= currentStep ? c.primary : c.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: i <= currentStep ? null : Border.all(color: c.borderSoft),
                ),
              ),
            ),
            if (i != stepCount - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// A horizontal row of category filter pills with icons, used on the
/// provider job feed.
class SahayogFilterChips extends StatelessWidget {
  const SahayogFilterChips({
    super.key,
    required this.labels,
    required this.icons,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final List<IconData> icons;

  /// -1 means "no filter applied".
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: labels.length,
        separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final selected = index == selectedIndex;
          return InkWell(
            onTap: () => onSelected(index),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              decoration: BoxDecoration(
                color: selected ? c.primarySoft : c.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: selected ? c.primary : c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icons[index], size: 15, color: selected ? c.primary : c.textMuted),
                  const SizedBox(width: 6),
                  Text(
                    labels[index],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? c.primary : c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
