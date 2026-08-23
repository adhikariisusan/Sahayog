import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/create_job_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/job_bids_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/submit_bid_screen.dart';
import 'package:sahayog_mobile/presentation/mode/mode_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobsAsync = ref.watch(jobsProvider);
    // Falls back to buy while the stored mode is still loading — should be
    // instantaneous in practice since AuthGate only reaches HomeScreen once
    // activeModeProvider has already resolved to a non-null value.
    final mode = ref.watch(activeModeProvider).value ?? MarketplaceMode.buy;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Sahayog'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SegmentedButton<MarketplaceMode>(
              segments: const [
                ButtonSegment(value: MarketplaceMode.buy, label: Text('Buy')),
                ButtonSegment(value: MarketplaceMode.sell, label: Text('Sell')),
              ],
              selected: {mode},
              onSelectionChanged: (selection) => ref.read(activeModeProvider.notifier).setMode(selection.first),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: () async {
              await ref.read(authRepositoryProvider).logout();
              ref.invalidate(isLoggedInProvider);
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 8),
            child: Text(
              mode == MarketplaceMode.buy ? 'My Jobs' : 'Available Jobs',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: jobsAsync.when(
              data: (jobs) => _JobList(jobs: jobs, canBid: mode == MarketplaceMode.sell),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Center(child: Text('Failed to load jobs: $error')),
            ),
          ),
        ],
      ),
      floatingActionButton: mode == MarketplaceMode.buy
          ? FloatingActionButton(
              tooltip: 'Create job',
              backgroundColor: AppColors.accentBlue,
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateJobScreen())),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

class _JobList extends StatelessWidget {
  const _JobList({required this.jobs, required this.canBid});

  final List<Job> jobs;
  final bool canBid;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) {
      return const Center(child: Text('No jobs yet.', style: TextStyle(color: AppColors.textMuted)));
    }

    return ListView.separated(
      padding: AppTheme.screenPadding.copyWith(top: 4, bottom: 96),
      itemCount: jobs.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final job = jobs[index];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            title: Text(job.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${job.description}\n${job.category} · \$${job.askingPrice}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            isThreeLine: true,
            trailing: Chip(
              label: Text(job.status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              backgroundColor: _statusColor(job.status).withValues(alpha: 0.12),
              labelStyle: TextStyle(color: _statusColor(job.status)),
              side: BorderSide.none,
              visualDensity: VisualDensity.compact,
            ),
            onTap: canBid
                ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SubmitBidScreen(job: job)))
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => JobBidsScreen(job: job))),
          ),
        );
      },
    );
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'DRAFT':
        return AppColors.textMuted;
      case 'PUBLISHED':
        return AppColors.accentBlue;
      case 'COMPLETED':
        return const Color(0xFF2E9E5B);
      default:
        return AppColors.gold;
    }
  }
}
