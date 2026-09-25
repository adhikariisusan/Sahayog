import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';

/// The client's own request, as a card on [MyRequestsScreen] — denser and
/// more transactional than [SahayogJobCard] (shared by both sides of the
/// marketplace elsewhere), built specifically for "what do I do next with
/// this one" rather than "should I take this job".
///
/// The trailing `⋮` opens the same screen a tap on the card does — every
/// edit/cancel/delete action already lives in `RequestDetailsScreen`'s own
/// menu, so this stays a second entry point rather than a second copy of
/// that logic.
class SahayogRequestCard extends StatelessWidget {
  const SahayogRequestCard({
    super.key,
    required this.job,
    required this.onTap,
    this.categoryName,
    this.categorySlug,
    this.trailingActions,
  });

  final Job job;
  final VoidCallback onTap;
  final String? categoryName;
  final String? categorySlug;
  final Widget? trailingActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final offerSummary = job.isSettled
        ? (job.acceptedProvider == null ? null : '${job.acceptedProvider!.fullName} · Rs. ${job.effectiveAmount}')
        : (job.openOfferCount == 0
            ? 'No offers yet'
            : job.openOfferCount == 1
                ? '1 offer to review'
                : '${job.openOfferCount} offers to review');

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
                    Text(
                      job.title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (categoryName != null)
                      Text(
                        categoryName!,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    else if (job.description.isNotEmpty)
                      Text(
                        job.description,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: SahayogStatusChip(status: job.status, compact: true)),
              IconButton(
                onPressed: onTap,
                icon: Icon(Icons.more_vert_rounded, color: c.textMuted, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                tooltip: 'Request options',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: c.borderSoft),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Budget', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      'Rs. ${job.effectiveAmount}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Offers', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      offerSummary ?? '—',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('View details'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  foregroundColor: c.primary,
                ),
              ),
            ],
          ),
          if (trailingActions != null) ...[
            const SizedBox(height: AppSpacing.md),
            trailingActions!,
          ],
        ],
      ),
    );
  }
}
