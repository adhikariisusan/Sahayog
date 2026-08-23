import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      body: jobsAsync.when(
        data: (jobs) => _JobList(jobs: jobs, canBid: mode == MarketplaceMode.sell),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Failed to load jobs: $error')),
      ),
      floatingActionButton: mode == MarketplaceMode.buy
          ? FloatingActionButton(
              tooltip: 'Create job',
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
      return const Center(child: Text('No jobs yet.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: jobs.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final job = jobs[index];
        return Card(
          child: ListTile(
            title: Text(job.title),
            subtitle: Text('${job.description}\n${job.category} · \$${job.askingPrice}'),
            isThreeLine: true,
            trailing: Chip(label: Text(job.status)),
            onTap: canBid
                ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SubmitBidScreen(job: job)))
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => JobBidsScreen(job: job))),
          ),
        );
      },
    );
  }
}
