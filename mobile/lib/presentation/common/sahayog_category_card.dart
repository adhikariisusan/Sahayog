import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';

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

/// A wide horizontal card for the home rails — the same information in a
/// landscape shape, with an explicit call to action.
class SahayogServiceCard extends StatelessWidget {
  const SahayogServiceCard({super.key, required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SizedBox(
      width: 240,
      child: AppSurface(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            CategoryGlyph(slug: category.slug, size: 48),
            const SizedBox(width: AppSpacing.md),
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
                    const SizedBox(height: 2),
                    Text(
                      category.description!,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Request',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(Icons.arrow_forward_rounded, size: 13, color: c.primary),
                    ],
                  ),
                ],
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
        width: 76,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: accent.withValues(alpha: 0.22)),
              ),
              child: Icon(iconForCategorySlug(category.slug), color: accent, size: 23),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              category.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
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
