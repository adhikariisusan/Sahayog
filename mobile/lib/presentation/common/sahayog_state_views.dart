import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';

/// A shimmering placeholder block. Used to build skeleton screens so a
/// loading list shows its eventual shape instead of a blank page with a
/// spinner in the middle.
class SahayogSkeletonBox extends StatefulWidget {
  const SahayogSkeletonBox({super.key, this.width, this.height = 14, this.radius = AppRadius.sm});

  final double? width;
  final double height;
  final double radius;

  @override
  State<SahayogSkeletonBox> createState() => _SahayogSkeletonBoxState();
}

class _SahayogSkeletonBoxState extends State<SahayogSkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(AppColors.surfaceTint, AppColors.fieldFill, _controller.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Generic centred spinner. Prefer a purpose-built skeleton
/// ([SahayogListSkeleton], [SahayogCardGridSkeleton]) wherever the eventual
/// layout is known — a spinner is the fallback, not the default.
class SahayogLoadingState extends StatelessWidget {
  const SahayogLoadingState({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
}

/// Skeleton for a vertical list of cards (requests, jobs, conversations).
class SahayogListSkeleton extends StatelessWidget {
  const SahayogListSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.lg),
      itemCount: itemCount,
      physics: const NeverScrollableScrollPhysics(),
      separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => const AppSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: SahayogSkeletonBox(height: 16)),
                SizedBox(width: AppSpacing.md),
                SahayogSkeletonBox(width: 64, height: 22, radius: AppRadius.pill),
              ],
            ),
            SizedBox(height: AppSpacing.md),
            SahayogSkeletonBox(height: 12),
            SizedBox(height: AppSpacing.sm),
            SahayogSkeletonBox(width: 180, height: 12),
            SizedBox(height: AppSpacing.lg),
            SahayogSkeletonBox(width: 100, height: 18),
          ],
        ),
      ),
    );
  }
}

/// Skeleton for a two-column card grid (categories, services).
class SahayogCardGridSkeleton extends StatelessWidget {
  const SahayogCardGridSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.lg),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 1.15,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) => const AppSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SahayogSkeletonBox(width: 46, height: 46, radius: AppRadius.md),
            Spacer(),
            SahayogSkeletonBox(height: 14),
            SizedBox(height: AppSpacing.sm),
            SahayogSkeletonBox(width: 70, height: 11),
          ],
        ),
      ),
    );
  }
}

/// A friendly, non-technical error view with a retry action. Never renders
/// the raw exception text — callers pass a short, human message instead.
class SahayogErrorState extends StatelessWidget {
  const SahayogErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: AppColors.surfaceTint, shape: BoxShape.circle),
              child: const Icon(Icons.cloud_off_rounded, color: AppColors.accentBlue, size: 28),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Something went wrong',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: 160,
                child: SahayogPrimaryButton(label: 'Try Again', onPressed: onRetry, compact: true),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// An intentional, polished empty state — never a blank page.
class SahayogEmptyState extends StatelessWidget {
  const SahayogEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.08), width: 6),
                ),
                child: Icon(icon, color: AppColors.accentBlue, size: 34),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(message!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: 220,
                  child: SahayogPrimaryButton(label: actionLabel!, onPressed: onAction),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
