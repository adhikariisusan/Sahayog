import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A compact, scrollable pill segmented control.
///
/// Replaces both Material's [SegmentedButton] (too tall and heavy for a
/// four-way filter sitting under a header) and the "four giant buttons"
/// dashboard pattern. Scrolls horizontally so labels never truncate on a
/// narrow phone.
class SahayogSegmentedTabs extends StatelessWidget {
  const SahayogSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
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
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                decoration: BoxDecoration(
                  color: selected ? AppColors.accentBlue : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: selected ? AppColors.accentBlue : AppColors.borderSoft),
                  boxShadow: selected ? AppShadows.card : AppShadows.none,
                ),
                child: Text(
                  labels[index],
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The stepped progress rail at the top of the guided request flow —
/// filled bars for completed steps, a wider bar for the current one.
class SahayogStepProgress extends StatelessWidget {
  const SahayogStepProgress({super.key, required this.stepCount, required this.currentStep});

  final int stepCount;

  /// Zero-based.
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < stepCount; i++) ...[
          Expanded(
            flex: i == currentStep ? 2 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              height: 5,
              decoration: BoxDecoration(
                color: i <= currentStep ? AppColors.accentBlue : AppColors.surfaceTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          if (i != stepCount - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}
