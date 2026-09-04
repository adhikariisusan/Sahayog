import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// A labelled block on a detail screen. Keeps every detail page on the same
/// rhythm instead of each inventing its own bold-text-then-gap pattern.
class SahayogDetailSection extends StatelessWidget {
  const SahayogDetailSection({super.key, required this.label, required this.child, this.action});

  final String label;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: context.colors.textMuted,
              ),
            ),
            ?action,
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

/// The prominent price readout used across detail screens.
class SahayogPriceBlock extends StatelessWidget {
  const SahayogPriceBlock({super.key, required this.label, required this.amount, this.icon});

  final String label;
  final String amount;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: c.primary.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
            child: Icon(icon ?? Icons.payments_outlined, color: c.primary, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Text(
            'Rs. $amount',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: c.primary,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
      ),
    );
  }
}
