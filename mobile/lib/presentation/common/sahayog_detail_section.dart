import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A labelled block on a detail screen — a small caps-ish label above its
/// content. Keeps every detail page using the same rhythm instead of each
/// one inventing its own bold-text-then-gap pattern.
class SahayogDetailSection extends StatelessWidget {
  const SahayogDetailSection({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.7,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

/// The prominent price readout used on both detail screens.
class SahayogPriceBlock extends StatelessWidget {
  const SahayogPriceBlock({super.key, required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: AppRadius.lgAll,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
            child: const Icon(Icons.payments_outlined, color: AppColors.accentBlue, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Text(
            'Rs. $amount',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primaryBlue),
          ),
        ],
      ),
    );
  }
}
