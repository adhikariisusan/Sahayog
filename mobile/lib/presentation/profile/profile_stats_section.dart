import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/user_stats.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// A provider's bid/hire/complete funnel, or a client's request history —
/// a handful of headline numbers, so a KPI row of stat tiles rather than
/// a chart (there's no time series or trend to plot, only current totals).
class ProfileStatsSection extends ConsumerWidget {
  const ProfileStatsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(userStatsProvider);

    return statsAsync.when(
      data: (stats) => _StatsGrid(stats: stats),
      // Not SahayogCardGridSkeleton: that one's own GridView isn't
      // shrinkWrap'd, which is fine as a screen's sole body but blows up
      // ("unbounded height") nested inside this screen's outer ListView —
      // this stays inside the same shrinkWrap'd grid shape _StatsGrid uses.
      loading: () => const _StatsGridSkeleton(),
      error: (error, stackTrace) => SahayogErrorState.forError(
        error,
        fallback: 'Unable to load your activity.',
        onRetry: () => ref.invalidate(userStatsProvider),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final UserStats stats;

  @override
  Widget build(BuildContext context) {
    final tiles = stats.isProvider
        ? [
            _StatTileData(
              icon: Icons.local_offer_outlined,
              value: '${stats.jobsBidCount}',
              label: 'Jobs bid on',
              color: context.colors.info,
            ),
            _StatTileData(
              icon: Icons.handshake_outlined,
              value: '${stats.jobsAcceptedCount}',
              label: 'Offers accepted',
              color: context.colors.primary,
            ),
            _StatTileData(
              icon: Icons.task_alt_rounded,
              value: '${stats.jobsCompletedCount}',
              label: 'Jobs completed',
              color: context.colors.verified,
            ),
            _StatTileData(
              icon: Icons.star_rounded,
              value: stats.ratingAvg == null ? '—' : stats.ratingAvg!.toStringAsFixed(1),
              label: stats.ratingCount == 0 ? 'No ratings yet' : '${stats.ratingCount} rating${stats.ratingCount == 1 ? '' : 's'}',
              color: context.colors.coin,
            ),
          ]
        : [
            _StatTileData(
              icon: Icons.receipt_long_outlined,
              value: '${stats.jobsPostedCount}',
              label: 'Requests posted',
              color: context.colors.info,
            ),
            _StatTileData(
              icon: Icons.pending_actions_outlined,
              value: '${stats.activeRequestsCount}',
              label: 'Active now',
              color: context.colors.primary,
            ),
            _StatTileData(
              icon: Icons.task_alt_rounded,
              value: '${stats.jobsClosedCount}',
              label: 'Completed & paid',
              color: context.colors.verified,
            ),
          ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.md,
      crossAxisSpacing: AppSpacing.md,
      childAspectRatio: 1.15,
      children: [for (final tile in tiles) _StatTile(data: tile)],
    );
  }
}

class _StatTileData {
  const _StatTileData({required this.icon, required this.value, required this.label, required this.color});

  final IconData icon;
  final String value;
  final String label;
  final Color color;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.data});

  final _StatTileData data;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: data.color.withValues(alpha: 0.14), borderRadius: AppRadius.smAll),
            child: Icon(data.icon, color: data.color, size: 17),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const SizedBox(height: 1),
          Text(
            data.label,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _StatsGridSkeleton extends StatelessWidget {
  const _StatsGridSkeleton();

  @override
  Widget build(BuildContext context) {
    return SahayogShimmerScope(
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 1.15,
        children: List.generate(
          4,
          (index) => AppSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                SahayogSkeletonBox(width: 32, height: 32, radius: AppRadius.sm),
                SizedBox(height: AppSpacing.sm),
                SahayogSkeletonBox(width: 40, height: 20),
                SizedBox(height: 4),
                SahayogSkeletonBox(width: 70, height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
