import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';

/// Drives every [SahayogSkeletonBox] beneath it from a single ticker.
///
/// One controller per box meant a four-item list skeleton ran 20 of them at
/// once, each rebuilding every frame — the most expensive screen in the app,
/// running at exactly the moment the device is already busy waiting on the
/// network. The scope collapses that to one.
class SahayogShimmerScope extends StatefulWidget {
  const SahayogShimmerScope({super.key, required this.child});

  final Widget child;

  @override
  State<SahayogShimmerScope> createState() => _SahayogShimmerScopeState();
}

class _SahayogShimmerScopeState extends State<SahayogShimmerScope> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced-motion users get static blocks. This also keeps the animation
    // out of widget tests that set it, so `pumpAndSettle` can still settle —
    // a repeating animation otherwise spins until the timeout.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ShimmerTicker(animation: _controller, child: widget.child);
  }
}

class _ShimmerTicker extends InheritedWidget {
  const _ShimmerTicker({required this.animation, required super.child});

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerTicker>()?.animation;

  @override
  bool updateShouldNotify(_ShimmerTicker oldWidget) => oldWidget.animation != animation;
}

/// A placeholder block. Shimmers only when wrapped in a
/// [SahayogShimmerScope]; standalone it renders as a static tinted box, which
/// is the correct fallback rather than silently starting its own ticker.
class SahayogSkeletonBox extends StatelessWidget {
  const SahayogSkeletonBox({super.key, this.width, this.height = 14, this.radius = AppRadius.sm});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final animation = _ShimmerTicker.maybeOf(context);

    if (animation == null) {
      return _box(AppColors.surfaceTint);
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) =>
          _box(Color.lerp(AppColors.surfaceTint, AppColors.fieldFill, animation.value)!),
    );
  }

  Widget _box(Color? color) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
  );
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
    return SahayogShimmerScope(
      child: ListView.separated(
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
    return SahayogShimmerScope(
      child: GridView.builder(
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
      ),
    );
  }
}

/// A friendly, non-technical error view with a retry action. Never renders
/// the raw exception text — callers pass a short, human message instead.
///
/// Prefer [SahayogErrorState.forError], which reads the typed [AppFailure]
/// thrown by the data layer and adapts the icon, headline and copy: "you are
/// offline" and "our server broke" are different problems with different user
/// actions, and collapsing them into one message leaves people stuck.
class SahayogErrorState extends StatelessWidget {
  const SahayogErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Something went wrong',
    this.icon = Icons.error_outline_rounded,
  });

  /// Builds the right variant for whatever the provider threw. [fallback] is
  /// used only for errors that aren't a typed [AppFailure] — a programming
  /// bug rather than a network condition.
  factory SahayogErrorState.forError(Object? error, {required String fallback, VoidCallback? onRetry}) {
    if (error is! AppFailure) {
      return SahayogErrorState(message: fallback, onRetry: onRetry);
    }
    return switch (error.kind) {
      FailureKind.offline => SahayogErrorState(
        icon: Icons.wifi_off_rounded,
        title: 'No internet connection',
        message: 'Check your mobile data or wifi, then try again.',
        onRetry: onRetry,
      ),
      FailureKind.timeout => SahayogErrorState(
        icon: Icons.hourglass_empty_rounded,
        title: 'That took too long',
        message: 'Your connection is very slow right now. Try again in a moment.',
        onRetry: onRetry,
      ),
      FailureKind.server => SahayogErrorState(
        icon: Icons.cloud_off_rounded,
        title: 'Sahayog is having trouble',
        message: 'This is on our side, not yours. Please try again shortly.',
        onRetry: onRetry,
      ),
      // A 401 is already being handled by SessionAwareHttpClient, which routes
      // back to login; this is just what shows during that hand-off.
      FailureKind.unauthorized => SahayogErrorState(
        icon: Icons.lock_outline_rounded,
        title: 'Please log in again',
        message: error.message,
      ),
      FailureKind.rejected => SahayogErrorState(
        icon: Icons.info_outline_rounded,
        title: 'That didn\'t work',
        message: error.message,
        onRetry: onRetry,
      ),
      FailureKind.unknown => SahayogErrorState(message: fallback, onRetry: onRetry),
    };
  }

  final String message;
  final String title;
  final IconData icon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: AppColors.surfaceTint, shape: BoxShape.circle),
              child: Icon(icon, color: AppColors.accentBlue, size: 28),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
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
