import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_job_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';

const _statusGroups = <Set<String>>[
  {'DRAFT', 'PUBLISHED'},
  {'BIDS_RECEIVED'},
  {'ACCEPTED', 'IN_PROGRESS'},
  {'COMPLETED'},
];

const _tabLabels = ['Active', 'Pending', 'Accepted', 'Completed'];

/// The Client's request list. A compact segmented filter rather than a
/// Material [TabBar] — same rhythm as the Provider's work inbox, so both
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
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: jobsAsync.when(
                data: (jobs) => _RequestList(jobs: jobs, statuses: _statusGroups[_tab]),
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
  const _RequestList({required this.jobs, required this.statuses});

  final List<Job> jobs;
  final Set<String> statuses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtered = jobs.where((job) => statuses.contains(job.status)).toList();
    final categories = ref.watch(categoriesProvider).maybeWhen(data: (c) => c, orElse: () => null);

    if (filtered.isEmpty) {
      return const SahayogEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No requests yet',
        message: 'Need help with something? Browse services and post a request.',
      );
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myJobsProvider),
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
            child: SahayogJobCard(
              job: job,
              categoryName: match?.name,
              categorySlug: match?.slug,
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => RequestDetailsScreen(job: job))),
            ),
          );
        },
      ),
    );
  }
}
