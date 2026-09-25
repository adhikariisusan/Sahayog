import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/categories/categories_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_illustrations.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_unread_dot.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/requests/request_card.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';

/// Grouped by what the client has to do next, not by backend status.
///
/// "Active/Pending/Accepted/Completed" required knowing which of those a
/// job with two offers waiting was in. These three answer the question
/// people actually have: is anyone available, is it happening, is it over?
const _statusGroups = <Set<String>>[
  {'DRAFT', 'PUBLISHED', 'BIDS_RECEIVED'},
  {'ACCEPTED', 'IN_PROGRESS', 'COMPLETED'},
  // CANCELLED and DISPUTED land here too — "no longer active", the same
  // reading "Finished" already has, rather than a fourth tab for two
  // terminal-ish states that are each fairly rare.
  {'CLOSED', 'CANCELLED', 'DISPUTED'},
];

const _tabLabels = ['Waiting for a provider', 'In progress', 'Finished'];

const _emptyCopy = [
  ('No open requests', 'Requests waiting for a provider will appear here.'),
  ('Nothing in progress', 'Once you hire someone, the job shows up here until it is paid for.'),
  ('Nothing finished yet', 'Jobs that are done and paid for are kept here.'),
];

/// The Client's request list. A compact segmented filter rather than a
/// Material [TabBar] — same rhythm as the Provider's work list, so both
/// sides of the app filter lists the same way.
class MyRequestsScreen extends ConsumerStatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  ConsumerState<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends ConsumerState<MyRequestsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final jobsAsync = ref.watch(myJobsProvider);
    final isRoot = !Navigator.of(context).canPop();
    final jobs = jobsAsync.maybeWhen(data: (jobs) => jobs, orElse: () => null);
    final counts = jobs == null ? null : [for (final statuses in _statusGroups) jobs.where((j) => statuses.contains(j.status)).length];

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(title: 'My Requests', subtitle: 'Everything you have asked for', showBack: !isRoot),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.sm),
              child: SahayogSegmentedTabs(
                labels: _tabLabels,
                counts: counts,
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: jobsAsync.when(
                data: (jobs) => _RequestList(
                  jobs: jobs,
                  statuses: _statusGroups[_tab],
                  emptyTitle: _emptyCopy[_tab].$1,
                  emptyMessage: _emptyCopy[_tab].$2,
                ),
                loading: () => const SahayogListSkeleton(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load your requests.',
                  onRetry: () => ref.invalidate(myJobsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestList extends ConsumerWidget {
  const _RequestList({
    required this.jobs,
    required this.statuses,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final List<Job> jobs;
  final Set<String> statuses;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtered = jobs.where((job) => statuses.contains(job.status)).toList();
    final categories = ref.watch(categoriesProvider).maybeWhen(data: (c) => c, orElse: () => null);

    if (filtered.isEmpty) {
      // The overall "you have never posted anything" case reads differently
      // from "this particular tab is empty" — only the very first tab, with
      // no requests anywhere, earns the bigger illustrated state; the other
      // two stay the plain icon state, since "finished" being empty when
      // "waiting" has 3 open requests isn't the same feeling as a blank app.
      final hasNoRequestsAtAll = jobs.isEmpty;
      return SahayogEmptyState(
        icon: Icons.receipt_long_outlined,
        title: hasNoRequestsAtAll ? 'No requests yet' : emptyTitle,
        message: hasNoRequestsAtAll
            ? 'You haven\'t requested any services. Find trusted people to help you.'
            : emptyMessage,
        illustration: hasNoRequestsAtAll ? const JobsEmptyIllustration() : null,
        actionLabel: hasNoRequestsAtAll ? 'Browse Services' : null,
        onAction: hasNoRequestsAtAll
            ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen()))
            : null,
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myJobsProvider);
        ref.invalidate(notificationSummaryProvider);
      },
      child: ListView.separated(
        padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.navBarClearance(context)),
        itemCount: filtered.length,
        separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          final job = filtered[index];
          Category? match;
          for (final c in categories ?? const <Category>[]) {
            if (c.id == job.categoryId) match = c;
          }

          return RepaintBoundary(
            child: SahayogRequestCard(
              job: job,
              categoryName: match?.name,
              categorySlug: match?.slug,
              trailingActions: SahayogUnreadBadge(jobId: job.id),
              onTap: () async {
                await Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => RequestDetailsScreen(job: job)));
                // Coming back, both the job and its unread state may have
                // changed — re-read rather than trusting the list.
                ref.invalidate(myJobsProvider);
                ref.invalidate(notificationSummaryProvider);
              },
            ),
          );
        },
      ),
    );
  }
}
