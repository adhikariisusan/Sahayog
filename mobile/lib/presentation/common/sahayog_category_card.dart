import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';

/// A category card for grid layouts.
///
/// Shows only real backend fields — [Category] carries no rating, price or
/// image, so the card leans on a tinted glyph and typography rather than
/// inventing numbers that would be fiction on screen.
class SahayogCategoryCard extends StatelessWidget {
  const SahayogCategoryCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        // Top-aligned rather than spaceBetween: with descriptions of
        // differing length, bottom-anchoring makes titles sit at different
        // heights across a row, which reads as sloppy alignment.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CategoryGlyph(slug: category.slug, size: 40),
            const SizedBox(height: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  category.name,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (category.description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    category.description!,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A compact, scannable row card for a dense "browse all services" list —
/// icon tile, name, one-line subtitle, trailing chevron. Two of these sit
/// side by side per row (see `Responsive`'s 2-column grids), which is why
/// it stays a tight horizontal row rather than `SahayogCategoryCard`'s
/// taller stacked layout.
class SahayogCompactCategoryCard extends StatelessWidget {
  const SahayogCompactCategoryCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = categoryAccentColorFor(context, category.slug);

    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      border: Border.all(color: c.borderSoft),
      child: Row(
        children: [
          CategoryGlyph(slug: category.slug, size: 40),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  category.name,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (category.description != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    category.description!,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(Icons.chevron_right_rounded, color: accent, size: 16),
          ),
        ],
      ),
    );
  }
}

/// A section header above a group of [SahayogCompactCategoryCard]s in the
/// "All Services" list — a leading glyph plus a title/subtitle pair, the
/// same shape `SahayogSectionHeader` uses without its "View all" action
/// (there is nothing to page to; the whole group is already on screen).
class SahayogCategoryGroupHeader extends StatelessWidget {
  const SahayogCategoryGroupHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Row(
      children: [
        Icon(icon, color: c.primary, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

/// A large hero card for the "Popular Services" rail — a bigger glyph over
/// a tinted panel, name and subtitle. Vector-only (no photographic
/// background), matching this codebase's existing illustration approach —
/// see `sahayog_illustrations.dart`'s docstring on why.
class SahayogFeaturedServiceCard extends StatelessWidget {
  const SahayogFeaturedServiceCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = categoryAccentColorFor(context, category.slug);

    return Expanded(
      child: AppSurface(
        onTap: onTap,
        radius: AppRadius.lg,
        padding: const EdgeInsets.all(AppSpacing.lg),
        color: accent.withValues(alpha: 0.1),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.18), borderRadius: AppRadius.mdAll),
              child: Icon(iconForCategorySlug(category.slug), color: accent, size: 24),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              category.name,
              style: Theme.of(context).textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (category.description != null) ...[
              const SizedBox(height: 2),
              Text(
                category.description!,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A surface that dips slightly on press, so a tap feels acknowledged before
/// the next screen arrives.
class _PressableSurface extends StatefulWidget {
  const _PressableSurface({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_PressableSurface> createState() => _PressableSurfaceState();
}

class _PressableSurfaceState extends State<_PressableSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: _pressed ? c.primarySoft : c.surface,
            borderRadius: AppRadius.cardAll,
            border: Border.all(color: _pressed ? c.primary.withValues(alpha: 0.4) : c.borderSoft),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// A card for the "Popular services" home rail — a category glyph, name,
/// description, and a real "Request Now" button (rather than a small
/// text-and-arrow link) so the call to action reads as an actual button
/// people recognize and tap with confidence.
class SahayogServiceCard extends StatelessWidget {
  const SahayogServiceCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: AppSurface(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            CategoryGlyph(slug: category.slug, size: 48),
            const SizedBox(height: AppSpacing.md),
            Text(
              category.name,
              style: Theme.of(context).textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (category.description != null) ...[
              const SizedBox(height: 2),
              Text(
                category.description!,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: SahayogPrimaryButton(
                label: 'Request Now',
                icon: Icons.arrow_forward_rounded,
                size: SahayogButtonSize.compact,
                // The card itself is already tappable (see AppSurface's
                // onTap above) — this button repeats the same action as an
                // explicit, recognizable call to action, matching what a
                // person expects to press rather than tapping the card at
                // large.
                onPressed: onTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The circular icon-and-label chip in the home categories rail.
class SahayogCategoryChip extends StatelessWidget {
  const SahayogCategoryChip({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = categoryAccentColorFor(context, category.slug);

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdAll,
      child: SizedBox(
        width: 84,
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: accent.withValues(alpha: 0.22)),
              ),
              child: Icon(iconForCategorySlug(category.slug), color: accent, size: 27),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              category.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.25,
                color: c.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tinted rounded-square icon tile shared across cards.
class CategoryGlyph extends StatelessWidget {
  const CategoryGlyph({super.key, required this.slug, this.size = 46});

  final String slug;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = categoryAccentColorFor(context, slug);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: AppRadius.mdAll),
      child: Icon(iconForCategorySlug(slug), color: accent, size: size * 0.46),
    );
  }
}
