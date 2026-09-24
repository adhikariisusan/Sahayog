import 'package:flutter/material.dart';
import 'package:sahayog_mobile/presentation/common/responsive.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';

/// A placeholder block.
///
/// Static by default. The previous build gave every box its own
/// [AnimationController] — twenty of them on one loading screen, all
/// rebuilding each frame at exactly the moment the device is already busy
/// waiting on the network. Loading should feel calm, so the shimmer is now
/// opt-in via [SahayogShimmerScope] and shares a single ticker.
class SahayogSkeletonBox extends StatelessWidget {
  const SahayogSkeletonBox({super.key, this.width, this.height = 14, this.radius = AppRadius.sm});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final animation = _ShimmerTicker.maybeOf(context);

    Widget box(Color color) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
        );

    if (animation == null) return box(c.surfaceSubtle);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => box(Color.lerp(c.surfaceSubtle, c.primarySoft, animation.value)!),
    );
  }
}

/// Drives every [SahayogSkeletonBox] beneath it from one ticker.
class SahayogShimmerScope extends StatefulWidget {
  const SahayogShimmerScope({super.key, required this.child});

  final Widget child;

  @override
  State<SahayogShimmerScope> createState() => _SahayogShimmerScopeState();
}

class _SahayogShimmerScopeState extends State<SahayogShimmerScope> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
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
  Widget build(BuildContext context) => _ShimmerTicker(animation: _controller, child: widget.child);
}

class _ShimmerTicker extends InheritedWidget {
  const _ShimmerTicker({required this.animation, required super.child});

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerTicker>()?.animation;

  @override
  bool updateShouldNotify(_ShimmerTicker oldWidget) => oldWidget.animation != animation;
}

/// Generic centred spinner. Prefer a purpose-built skeleton wherever the
/// eventual layout is known — a spinner is the fallback, not the default.
class SahayogLoadingState extends StatelessWidget {
  const SahayogLoadingState({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
}

/// Skeleton for a vertical list of cards.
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
                  SahayogSkeletonBox(width: 40, height: 40, radius: AppRadius.md),
                  SizedBox(width: AppSpacing.md),
                  Expanded(child: SahayogSkeletonBox(height: 15)),
                  SizedBox(width: AppSpacing.md),
                  SahayogSkeletonBox(width: 60, height: 22, radius: AppRadius.pill),
                ],
              ),
              SizedBox(height: AppSpacing.lg),
              SahayogSkeletonBox(height: 12),
              SizedBox(height: AppSpacing.sm),
              SahayogSkeletonBox(width: 180, height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton for a two-column card grid.
class SahayogCardGridSkeleton extends StatelessWidget {
  const SahayogCardGridSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return SahayogShimmerScope(
      child: GridView.builder(
        padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.lg),
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: Responsive.categoryGrid(),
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

/// A friendly, non-technical error view. Never renders raw exception text.
///
/// Prefer [SahayogErrorState.forError], which reads the typed [AppFailure]
/// from the data layer: "you are offline" and "our server broke" are
/// different problems with different user actions, and collapsing them into
/// one message leaves people stuck.
class SahayogErrorState extends StatelessWidget {
  const SahayogErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Something went wrong',
    this.icon = Icons.error_outline_rounded,
    this.tone = SahayogErrorTone.neutral,
  });

  factory SahayogErrorState.forError(
    Object? error, {
    required String fallback,
    VoidCallback? onRetry,
  }) {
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
      FailureKind.unauthorized => SahayogErrorState(
          icon: Icons.lock_outline_rounded,
          title: 'Please log in again',
          message: error.message,
          tone: SahayogErrorTone.warning,
        ),
      FailureKind.rejected => SahayogErrorState(
          icon: Icons.info_outline_rounded,
          title: 'That didn\'t work',
          message: error.message,
          onRetry: onRetry,
          tone: SahayogErrorTone.warning,
        ),
      FailureKind.unknown => SahayogErrorState(message: fallback, onRetry: onRetry),
    };
  }

  final String message;
  final String title;
  final IconData icon;
  final VoidCallback? onRetry;
  final SahayogErrorTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = tone == SahayogErrorTone.warning ? c.warning : c.primary;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, color: accent, size: 28),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: 170,
                child: SahayogPrimaryButton(
                  label: 'Try Again',
                  icon: Icons.refresh_rounded,
                  onPressed: onRetry,
                  size: SahayogButtonSize.compact,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Whether an error reads as a system problem (neutral) or as something the
/// user needs to act on (warning).
enum SahayogErrorTone { neutral, warning }

/// An intentional, polished empty state — never a blank page.
class SahayogEmptyState extends StatelessWidget {
  const SahayogEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.illustration,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// A larger, on-brand illustration (see `sahayog_illustrations.dart`) to
  /// show instead of the plain glyph, for the handful of empty states that
  /// earn the extra visual weight — most stay on the restrained circular
  /// icon below, which is why this replaces it only when supplied rather
  /// than becoming the default for all 14+ existing call sites.
  final Widget? illustration;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (illustration != null)
              illustration!
            else
              // A restrained glyph, not an oversized illustration.
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.primary.withValues(alpha: 0.12), width: 5),
                ),
                child: Icon(icon, color: c.primary, size: 30),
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
            if (secondaryActionLabel != null && onSecondaryAction != null) ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: 220,
                child: SahayogSecondaryButton(
                  label: secondaryActionLabel!,
                  onPressed: onSecondaryAction,
                  size: SahayogButtonSize.compact,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A quiet inline banner for degraded connectivity.
///
/// Deliberately not a full red error screen: being offline is a condition,
/// not a failure, and the content underneath is usually still worth reading.
class SahayogOfflineBanner extends StatelessWidget {
  const SahayogOfflineBanner({super.key, this.onRetry, this.message});

  final VoidCallback? onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      margin: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: c.warning.withValues(alpha: 0.1),
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: c.warning.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: c.warning),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "You're offline",
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13.5, color: c.warning),
                ),
                Text(
                  message ?? 'Some information may be outdated.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: c.warning,
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}
