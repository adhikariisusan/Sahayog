import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_job_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/provider/widgets/suggest_price_dialog.dart';

enum _ProviderTab { jobs, pending, accepted, completed }

/// The Provider's primary screen — a work inbox, not a dashboard. Shows
/// jobs matching the provider's own selected categories, with an internal
/// Jobs/Pending/Accepted/Completed segmented view rather than separate
/// bottom-nav tabs (see provider_shell.dart for the outer navigation).
class ProviderHomeScreen extends ConsumerStatefulWidget {
  const ProviderHomeScreen({super.key});

  @override
  ConsumerState<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends ConsumerState<ProviderHomeScreen> {
  _ProviderTab _tab = _ProviderTab.jobs;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    final myCategoriesAsync = ref.watch(myCategoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: userAsync.maybeWhen(
                          data: (user) => Text(
                            'Good day, ${user.fullName}',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                          orElse: () => const Text('Good day', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(
                          context,
                        ).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                        icon: const Icon(Icons.notifications_none, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const Text('Find work near you', style: TextStyle(color: AppColors.textMuted)),
                  const SizedBox(height: 14),
                  SahayogSearchBar(
                    hintText: 'Search jobs...',
                    onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 14),
                  myCategoriesAsync.maybeWhen(
                    data: (categories) => Row(
                      children: [
                        const Text('Your Services: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                        Expanded(
                          child: Text(
                            categories.isEmpty ? 'None selected yet' : categories.map((c) => c.name).join(' · '),
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                          onPressed: () => Navigator.of(
                            context,
                          ).push(MaterialPageRoute(builder: (_) => const ProviderServicesScreen())),
                          child: const Text('Manage', style: TextStyle(fontSize: 12.5)),
                        ),
                      ],
                    ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<_ProviderTab>(
                    segments: const [
                      ButtonSegment(value: _ProviderTab.jobs, label: Text('Jobs')),
                      ButtonSegment(value: _ProviderTab.pending, label: Text('Pending')),
                      ButtonSegment(value: _ProviderTab.accepted, label: Text('Accepted')),
                      ButtonSegment(value: _ProviderTab.completed, label: Text('Completed')),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (selection) => setState(() => _tab = selection.first),
                  ),
                ],
              ),
            ),
            Expanded(
              child: myCategoriesAsync.when(
                data: (categories) => _TabBody(
                  tab: _tab,
                  categoryIds: categories.map((c) => c.id).toList(),
                  query: _query,
                ),
                loading: () => const SahayogLoadingState(),
                error: (error, stackTrace) => SahayogErrorState(
                  message: 'Unable to load your services.',
                  onRetry: () => ref.invalidate(myCategoriesProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabBody extends ConsumerWidget {
  const _TabBody({required this.tab, required this.categoryIds, required this.query});

  final _ProviderTab tab;
  final List<String> categoryIds;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (tab) {
      case _ProviderTab.jobs:
        return _JobsFeed(categoryIds: categoryIds, query: query);
      case _ProviderTab.pending:
        return _MyBidsList(query: query, statuses: const {'PENDING'}, jobStatuses: null);
      case _ProviderTab.accepted:
        return _MyBidsList(query: query, statuses: const {'ACCEPTED'}, jobStatuses: const {'ACCEPTED', 'IN_PROGRESS'});
      case _ProviderTab.completed:
        return _MyBidsList(query: query, statuses: const {'ACCEPTED'}, jobStatuses: const {'COMPLETED'});
    }
  }
}

class _JobsFeed extends ConsumerWidget {
  const _JobsFeed({required this.categoryIds, required this.query});

  final List<String> categoryIds;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobsAsync = ref.watch(providerFeedJobsProvider(categoryIds.isEmpty ? null : categoryIds));

    return jobsAsync.when(
      data: (jobs) {
        final open = jobs.where((j) => j.status == 'PUBLISHED' || j.status == 'BIDS_RECEIVED');
        final filtered = query.isEmpty
            ? open.toList()
            : open
                  .where(
                    (j) => j.title.toLowerCase().contains(query) || j.description.toLowerCase().contains(query),
                  )
                  .toList();

        if (categoryIds.isEmpty) {
          return const SahayogEmptyState(
            icon: Icons.handyman_outlined,
            title: 'No services selected',
            message: 'Choose the services you offer to start seeing matching jobs.',
          );
        }
        if (filtered.isEmpty) {
          return const SahayogEmptyState(
            icon: Icons.inbox_outlined,
            title: 'No jobs available right now',
            message: 'New requests matching your services will show up here.',
          );
        }

        return ListView.separated(
          padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 16),
          itemCount: filtered.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _AvailableJobCard(job: filtered[index]),
        );
      },
      loading: () => const SahayogLoadingState(),
      error: (error, stackTrace) => SahayogErrorState(
        message: 'Unable to load jobs.',
        onRetry: () => ref.invalidate(providerFeedJobsProvider(categoryIds.isEmpty ? null : categoryIds)),
      ),
    );
  }
}

class _AvailableJobCard extends ConsumerStatefulWidget {
  const _AvailableJobCard({required this.job});

  final Job job;

  @override
  ConsumerState<_AvailableJobCard> createState() => _AvailableJobCardState();
}

class _AvailableJobCardState extends ConsumerState<_AvailableJobCard> {
  bool _isSubmitting = false;

  Future<void> _accept() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Accept this job?'),
        content: Text('Accept this job for Rs. ${widget.job.offeredAmount}?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          SahayogPrimaryButton(label: 'Accept', onPressed: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(bidRepositoryProvider).acceptOffer(widget.job.id);
      ref.invalidate(providerFeedJobsProvider(null));
      ref.invalidate(myBidsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Job accepted!')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to accept this job. It may already be taken.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _suggestPrice() async {
    final amount = await showSuggestPriceDialog(context, widget.job);
    if (amount == null) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(bidRepositoryProvider).submitBid(jobId: widget.job.id, amount: amount);
      ref.invalidate(myBidsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offer sent!')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to send your offer. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SahayogJobCard(
      job: widget.job,
      trailingActions: Row(
        children: [
          Expanded(
            child: SahayogPrimaryButton(label: 'Accept', isLoading: _isSubmitting, onPressed: _accept),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: _isSubmitting ? null : _suggestPrice,
              child: const Text('Suggest Price'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyBidsList extends ConsumerWidget {
  const _MyBidsList({required this.query, required this.statuses, required this.jobStatuses});

  final String query;
  final Set<String> statuses;
  final Set<String>? jobStatuses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bidsAsync = ref.watch(myBidsProvider);
    final jobsAsync = ref.watch(jobsProvider);

    return bidsAsync.when(
      data: (bids) => jobsAsync.when(
        data: (jobs) {
          final jobsById = {for (final job in jobs) job.id: job};
          final pairs = <(Bid, Job)>[];
          for (final bid in bids) {
            if (!statuses.contains(bid.status)) continue;
            final job = jobsById[bid.jobId];
            if (job == null) continue;
            if (jobStatuses != null && !jobStatuses!.contains(job.status)) continue;
            if (query.isNotEmpty &&
                !job.title.toLowerCase().contains(query) &&
                !job.description.toLowerCase().contains(query)) {
              continue;
            }
            pairs.add((bid, job));
          }

          if (pairs.isEmpty) {
            return const SahayogEmptyState(icon: Icons.inbox_outlined, title: 'Nothing here yet');
          }

          return ListView.separated(
            padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 16),
            itemCount: pairs.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final (bid, job) = pairs[index];
              return SahayogJobCard(
                job: job,
                trailingActions: bid.status == 'PENDING'
                    ? Text(
                        'You suggested Rs. ${bid.amount} — waiting for client',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                      )
                    : Text(
                        'Agreed price: Rs. ${bid.amount}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                      ),
              );
            },
          );
        },
        loading: () => const SahayogLoadingState(),
        error: (error, stackTrace) => const SahayogErrorState(message: 'Unable to load jobs.'),
      ),
      loading: () => const SahayogLoadingState(),
      error: (error, stackTrace) => SahayogErrorState(
        message: 'Unable to load your offers.',
        onRetry: () => ref.invalidate(myBidsProvider),
      ),
    );
  }
}
