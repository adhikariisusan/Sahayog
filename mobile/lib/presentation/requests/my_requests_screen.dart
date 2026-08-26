import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_job_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';

const _activeStatuses = {'DRAFT', 'PUBLISHED'};
const _pendingStatuses = {'BIDS_RECEIVED'};
const _acceptedStatuses = {'ACCEPTED', 'IN_PROGRESS'};
const _completedStatuses = {'COMPLETED'};

class MyRequestsScreen extends ConsumerWidget {
  const MyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobsAsync = ref.watch(myJobsProvider);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text('My Requests'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Active'),
              Tab(text: 'Pending'),
              Tab(text: 'Accepted'),
              Tab(text: 'Completed'),
            ],
          ),
        ),
        body: jobsAsync.when(
          data: (jobs) => TabBarView(
            children: [
              _RequestList(jobs: jobs, statuses: _activeStatuses),
              _RequestList(jobs: jobs, statuses: _pendingStatuses),
              _RequestList(jobs: jobs, statuses: _acceptedStatuses),
              _RequestList(jobs: jobs, statuses: _completedStatuses),
            ],
          ),
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load your requests.',
            onRetry: () => ref.invalidate(myJobsProvider),
          ),
        ),
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({required this.jobs, required this.statuses});

  final List<Job> jobs;
  final Set<String> statuses;

  @override
  Widget build(BuildContext context) {
    final filtered = jobs.where((job) => statuses.contains(job.status)).toList();

    if (filtered.isEmpty) {
      return const SahayogEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Nothing here yet',
        message: 'Requests will show up here as their status changes.',
      );
    }

    return ListView.separated(
      padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 16),
      itemCount: filtered.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final job = filtered[index];
        return SahayogJobCard(
          job: job,
          onTap: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestDetailsScreen(job: job))),
        );
      },
    );
  }
}
