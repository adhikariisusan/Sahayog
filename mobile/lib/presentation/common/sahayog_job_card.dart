import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';

/// A job/request summary card, used by both sides of the marketplace.
///
/// Shows only fields the backend actually returns (title, description,
/// offered amount, status, address) plus [metaLine], which callers pass when
/// they have genuinely resolved extra context — e.g. the Provider job feed
/// passes real distance/ETA from `GET /jobs/{id}/route`. Nothing here is
/// fabricated: there is no schedule field on `Job`, so no card invents one.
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

  /// Resolved category name, when the caller has the category list to hand.
  final String? categoryName;
  final String? categorySlug;

  /// A short secondary line, e.g. "2.4 km away · Approx. 12 min".
  final String? metaLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: AppRadius.mdAll),
                child: Icon(
                  iconForCategorySlug(categorySlug ?? ''),
                  color: AppColors.accentBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (categoryName != null)
                      Text(
                        categoryName!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.accentBlue,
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
              SahayogStatusChip(status: job.status),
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
              Text(
                'Rs. ${job.offeredAmount}',
                style: theme.textTheme.titleMedium?.copyWith(color: AppColors.textPrimary),
              ),
              if (metaLine != null) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.near_me_outlined, size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          metaLine!,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (job.address != null && job.address!.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.place_outlined, size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          job.address!,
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
            const Divider(height: 1, color: AppColors.borderSoft),
            const SizedBox(height: AppSpacing.md),
            trailingActions!,
          ],
        ],
      ),
    );
  }
}
