import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/presentation/admin/admin_dispute_resolve_screen.dart';
import 'package:sahayog_mobile/presentation/admin/admin_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// The admin's queue: every job currently DISPUTED. Only reachable from the
/// Profile screen's Admin section, which only shows for `user.isAdmin` —
/// this screen itself relies on the backend's own 403 as the real gate.
class AdminDisputesScreen extends ConsumerWidget {
  const AdminDisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobsAsync = ref.watch(disputedJobsProvider);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Disputed Jobs'),
            Expanded(
              child: jobsAsync.when(
                data: (jobs) {
                  if (jobs.isEmpty) {
                    return const SahayogEmptyState(
                      icon: Icons.task_alt_rounded,
                      title: 'No disputes open',
                      message: 'Every dispute has been resolved.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(disputedJobsProvider.future),
                    child: ListView.builder(
                      padding: AppSpacing.page.copyWith(
                        top: AppSpacing.sm,
                        bottom: AppSpacing.navBarClearance(context),
                      ),
                      itemCount: jobs.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _DisputedJobCard(job: jobs[index], ref: ref),
                      ),
                    ),
                  );
                },
                loading: () => const SahayogLoadingState(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load disputed jobs.',
                  onRetry: () => ref.invalidate(disputedJobsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisputedJobCard extends StatelessWidget {
  const _DisputedJobCard({required this.job, required this.ref});

  final DisputedJob job;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return InkWell(
      borderRadius: AppRadius.cardAll,
      onTap: () async {
        final resolved = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => AdminDisputeResolveScreen(job: job)),
        );
        if (resolved == true) {
          ref.invalidate(disputedJobsProvider);
        }
      },
      child: AppSurface(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    job.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Rs. ${job.effectiveAmount}',
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                if (job.client != null) ...[
                  SahayogAvatar(participant: job.client, size: 24),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      job.client!.fullName,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Icon(Icons.swap_horiz_rounded, size: 14, color: c.textMuted),
                  const SizedBox(width: AppSpacing.md),
                ],
                if (job.acceptedProvider != null) ...[
                  SahayogAvatar(participant: job.acceptedProvider, size: 24),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      job.acceptedProvider!.fullName,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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
