import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_job_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/contact_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_job_detail_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/common/job_progress_indicator.dart';
import 'package:sahayog_mobile/presentation/provider/widgets/suggest_price_dialog.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';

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
                      const _CoinBadge(),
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

class _CoinBadge extends ConsumerWidget {
  const _CoinBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(coinWalletProvider);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen())),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: walletAsync.maybeWhen(
          data: (wallet) => Text('🪙 ${wallet.balance}', style: const TextStyle(fontWeight: FontWeight.w700)),
          orElse: () => const SizedBox.shrink(),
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
        return _MyBidsList(
          query: query,
          statuses: const {'ACCEPTED'},
          jobStatuses: const {'ACCEPTED', 'IN_PROGRESS'},
          showWorkActions: true,
        );
      case _ProviderTab.completed:
        return _MyBidsList(
          query: query,
          statuses: const {'ACCEPTED'},
          jobStatuses: const {'COMPLETED'},
          showWorkActions: true,
        );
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
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => ProviderJobDetailScreen(job: widget.job))),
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
  const _MyBidsList({
    required this.query,
    required this.statuses,
    required this.jobStatuses,
    this.showWorkActions = false,
  });

  final String query;
  final Set<String> statuses;
  final Set<String>? jobStatuses;
  final bool showWorkActions;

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
              if (!showWorkActions) {
                return SahayogJobCard(
                  job: job,
                  trailingActions: Text(
                    'You suggested Rs. ${bid.amount} — waiting for client',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                  ),
                );
              }
              return _AcceptedJobCard(job: job, agreedAmount: bid.amount);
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

/// A job card for the Accepted/Completed tabs: shows progress, Start/
/// Complete Work actions, a Chat entry point, and the client's contact —
/// locked until COMPLETED, per the backend's contact_service rules.
class _AcceptedJobCard extends ConsumerStatefulWidget {
  const _AcceptedJobCard({required this.job, required this.agreedAmount});

  final Job job;
  final String agreedAmount;

  @override
  ConsumerState<_AcceptedJobCard> createState() => _AcceptedJobCardState();
}

class _AcceptedJobCardState extends ConsumerState<_AcceptedJobCard> {
  bool _isSubmitting = false;

  Future<void> _startWork() async {
    setState(() => _isSubmitting = true);
    try {
      await ref.read(jobLifecycleActionsProvider).startWork(widget.job.id);
      ref.invalidate(myBidsProvider);
      ref.invalidate(jobsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to start work. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _completeWork() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark work complete?'),
        content: const Text('This confirms the job is finished and cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          SahayogPrimaryButton(label: 'Complete', onPressed: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(jobLifecycleActionsProvider).completeWork(widget.job.id);
      ref.invalidate(myBidsProvider);
      ref.invalidate(jobsProvider);
      ref.invalidate(coinWalletProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Job completed — coins on their way!')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to complete this job. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openChat() async {
    try {
      final conversation = await ref.read(chatRepositoryProvider).getConversationForJob(widget.job.id);
      if (conversation == null) return;
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(conversation: conversation, jobTitle: widget.job.title),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to open chat right now.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final contactAsync = job.status == 'COMPLETED' ? ref.watch(jobContactProvider(job.id)) : null;

    return SahayogJobCard(
      job: job,
      trailingActions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Agreed price: Rs. ${widget.agreedAmount}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          JobProgressIndicator(status: job.status),
          const SizedBox(height: 12),
          Row(
            children: [
              if (job.status == 'ACCEPTED')
                Expanded(
                  child: SahayogPrimaryButton(
                    label: 'Start Work',
                    isLoading: _isSubmitting,
                    onPressed: _startWork,
                  ),
                )
              else if (job.status == 'IN_PROGRESS')
                Expanded(
                  child: SahayogPrimaryButton(
                    label: 'Mark Work Complete',
                    isLoading: _isSubmitting,
                    onPressed: _completeWork,
                  ),
                ),
              if (job.status != 'COMPLETED') const SizedBox(width: 10),
              if (job.status != 'COMPLETED')
                OutlinedButton(onPressed: _openChat, child: const Text('Chat')),
            ],
          ),
          if (job.status == 'COMPLETED') ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _openChat,
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: const Text('Chat'),
            ),
          ],
          const SizedBox(height: 12),
          const Text('Client Contact', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
          const SizedBox(height: 4),
          if (job.status != 'COMPLETED')
            const Text(
              '🔒 Available after job completion',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
            )
          else
            contactAsync!.when(
              data: (phone) => Text(
                '📞 $phone',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentBlue),
              ),
              loading: () => const Text('Loading...', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              error: (error, stackTrace) => const Text(
                'Unable to load contact.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}
