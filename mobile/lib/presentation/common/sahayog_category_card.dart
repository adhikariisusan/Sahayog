import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';

/// A category card for grid layouts (Categories screen, service browsing).
///
/// Shows only real backend fields — [Category] has no rating, price or image,
/// so the card leans on a tinted icon tile and typography for its visual
/// weight rather than inventing numbers that would be fiction on screen.
class SahayogCategoryCard extends StatelessWidget {
  const SahayogCategoryCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CategoryGlyph(slug: category.slug),
          const Spacer(),
          Text(
            category.name,
            style: Theme.of(context).textTheme.titleSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (category.description != null) ...[
            const SizedBox(height: 3),
            Text(
              category.description!,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// A wide horizontal card for the Home rails — same information as
/// [SahayogCategoryCard] in a landscape shape.
class SahayogServiceCard extends StatelessWidget {
  const SahayogServiceCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      child: AppSurface(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _CategoryGlyph(slug: category.slug, tinted: true),
            const SizedBox(height: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.name,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Request now',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.accentBlue, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_forward_rounded, size: 13, color: AppColors.accentBlue),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The tappable icon-and-label chip used in the Home categories rail.
class SahayogCategoryChip extends StatelessWidget {
  const SahayogCategoryChip({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: SizedBox(
        width: 78,
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                boxShadow: AppShadows.card,
                border: Border.all(color: AppColors.borderSoft),
              ),
              child: Icon(iconForCategorySlug(category.slug), color: AppColors.accentBlue, size: 25),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              category.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.25,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tinted rounded-square icon tile shared by the category cards.
class _CategoryGlyph extends StatelessWidget {
  const _CategoryGlyph({required this.slug, this.tinted = false});

  final String slug;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: tinted ? AppColors.accentBlue.withValues(alpha: 0.09) : AppColors.surfaceTint,
        borderRadius: AppRadius.mdAll,
      ),
      child: Icon(iconForCategorySlug(slug), color: AppColors.accentBlue, size: 22),
    );
  }
}
