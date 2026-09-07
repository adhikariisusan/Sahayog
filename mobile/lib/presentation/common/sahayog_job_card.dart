import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';

/// A job/request summary card, used by both sides of the marketplace.
///
/// Built to be scanned: category, then title, then the two facts that decide
/// whether to tap — price and where it is. Shows only fields the backend
/// actually returns, plus [metaLine] where the caller has genuinely resolved
/// extra context (the provider feed passes real distance from
/// `GET /jobs/{id}/route`). There is no schedule field on `Job`, so no card
/// invents one.
class SahayogJobCard extends StatelessWidget {
  const SahayogJobCard({
    super.key,
    required this.job,
    this.onTap,
    this.trailingActions,
    this.categoryName,
    this.categorySlug,
    this.metaLine,
  });

  final Job job;
  final VoidCallback? onTap;
  final Widget? trailingActions;
  final String? categoryName;
  final String? categorySlug;

  /// e.g. "2.4 km · ~12 min".
  final String? metaLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final location = job.address;

    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryGlyph(slug: categorySlug ?? '', size: 42),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (categoryName != null)
                      Text(
                        categoryName!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(
                      job.title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Flexible, not fixed: the chip sits beside an Expanded title,
              // so an unbounded chip overflows the row the moment a status
              // label gets longer or the user turns text size up. Shrinking
              // it is always better than breaking the card.
              Flexible(child: SahayogStatusChip(status: job.status, compact: true)),
            ],
          ),
          if (job.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              job.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              // Price is the number people scan for, so it gets the heaviest
              // weight on the card and tabular figures so columns line up.
              Text(
                'Rs. ${job.offeredAmount}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (metaLine != null || (location != null && location.isNotEmpty)) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        metaLine != null ? Icons.near_me_outlined : Icons.place_outlined,
                        size: 14,
                        color: c.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          metaLine ?? location!,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (trailingActions != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Divider(height: 1, color: c.borderSoft),
            const SizedBox(height: AppSpacing.md),
            trailingActions!,
          ],
        ],
      ),
    );
  }
}
