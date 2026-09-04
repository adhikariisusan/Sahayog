import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/job_progress_indicator.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_job_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/contact_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_job_detail_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/provider/widgets/suggest_price_dialog.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';

enum _ProviderTab { jobs, pending, accepted, completed }

const _tabLabels = ['Jobs', 'Pending', 'Accepted', 'Completed'];

/// The Provider's primary screen — a work inbox, not a dashboard.
///
/// Deliberately a different shape from the Client's discovery home: the
/// Provider's question is "what work is near me?", so the screen opens
/// straight onto a filtered feed of real jobs with price and distance,
/// rather than headline copy and browsing rails.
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
    final myCategoriesAsync = ref.watch(myCategoriesProvider);

    return SahayogScaffold(
      gradient: true,
      gradientColors: context.colors.headerWash,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.md),
              child: const _ProviderHeader(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Padding(
              padding: AppSpacing.page,
              child: SahayogSearchBar(
                hintText: 'Search jobs...',
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Padding(padding: AppSpacing.page, child: _MyServicesStrip()),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: AppSpacing.page,
              child: SahayogSegmentedTabs(
                labels: _tabLabels,
                selectedIndex: _ProviderTab.values.indexOf(_tab),
                onSelected: (index) => setState(() => _tab = _ProviderTab.values[index]),
              ),
            ),
            Expanded(
              child: myCategoriesAsync.when(
                data: (categories) =>
                    _TabBody(tab: _tab, categoryIds: categories.map((c) => c.id).toList(), query: _query),
                loading: () => const SahayogListSkeleton(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load your services.',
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

class _ProviderHeader extends ConsumerWidget {
  const _ProviderHeader();

  /// Greets by time of day — a small touch that makes the work inbox feel
  /// like it belongs to the person opening it.
  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final theme = Theme.of(context);
    final firstName = userAsync.maybeWhen(
      data: (user) => user.fullName.trim().split(' ').first,
      orElse: () => null,
    );
    final hasUnread = ref
        .watch(notificationsProvider)
        .maybeWhen(data: (notifications) => notifications.any((n) => !n.isRead), orElse: () => false);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                firstName == null ? _greeting : '$_greeting, $firstName',
                style: theme.textTheme.headlineSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text('Find work near you', style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const _CoinBadge(),
        const SizedBox(width: AppSpacing.sm),
        SahayogCircleButton(
          icon: Icons.notifications_none_rounded,
          badge: hasUnread,
          semanticLabel: 'Notifications',
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
        ),
      ],
    );
  }
}

/// Sahayog Coins, kept deliberately subtle — a small pill, not a headline.
class _CoinBadge extends ConsumerWidget {
  const _CoinBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(coinWalletProvider);

    return walletAsync.maybeWhen(
      data: (wallet) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen())),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: context.colors.coin.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.monetization_on_rounded, size: 17, color: context.colors.coin),
              const SizedBox(width: 5),
              Text(
                '${wallet.balance}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: context.colors.coinText,
                ),
              ),
            ],
          ),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }
}

/// The provider's selected service categories, with a shortcut to edit them.
class _MyServicesStrip extends ConsumerWidget {
  const _MyServicesStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(myCategoriesProvider)
        .maybeWhen(
          data: (categories) => Row(
            children: [
              Icon(Icons.handyman_outlined, size: 15, color: context.colors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  categories.isEmpty
                      ? 'No services selected yet'
                      : categories.map((c) => c.name).join('  ·  '),
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  minimumSize: const Size(48, 44),
                ),
                onPressed: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const ProviderServicesScreen())),
                child: const Text('Manage', style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          orElse: () => const SizedBox.shrink(),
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

/// Resolves a job's category name/slug from the cached category list, so
/// job cards can show a real category label instead of a bare id.
({String? name, String? slug}) categoryLabelFor(WidgetRef ref, String categoryId) {
  final categories = ref.watch(categoriesProvider).maybeWhen(data: (c) => c, orElse: () => null);
  if (categories == null) return (name: null, slug: null);
  for (final Category c in categories) {
    if (c.id == categoryId) return (name: c.name, slug: c.slug);
  }
  return (name: null, slug: null);
}

class _JobsFeed extends ConsumerWidget {
  const _JobsFeed({required this.categoryIds, required this.query});

  final List<String> categoryIds;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final familyArg = categoryIds.isEmpty ? null : categoryIds;
    final jobsAsync = ref.watch(providerFeedJobsProvider(familyArg));

    if (categoryIds.isEmpty) {
      return SahayogEmptyState(
        icon: Icons.handyman_outlined,
        title: 'No services selected',
        message: 'Choose the services you offer to start seeing matching jobs.',
        actionLabel: 'Choose Services',
        onAction: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProviderServicesScreen())),
      );
    }

    return jobsAsync.when(
      data: (jobs) {
        final open = jobs.where((j) => j.status == 'PUBLISHED' || j.status == 'BIDS_RECEIVED');
        final filtered = query.isEmpty
            ? open.toList()
            : open
                  .where(
                    (j) =>
                        j.title.toLowerCase().contains(query) || j.description.toLowerCase().contains(query),
                  )
                  .toList();

        if (filtered.isEmpty) {
          return const SahayogEmptyState(
            icon: Icons.inbox_outlined,
            title: 'No jobs nearby right now',
            message: 'New opportunities matching your services will appear here.',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(providerFeedJobsProvider(familyArg)),
          child: ListView.separated(
            padding: AppSpacing.page.copyWith(
              top: AppSpacing.lg,
              bottom: AppSpacing.navBarClearance(context),
            ),
            itemCount: filtered.length,
            separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) => RepaintBoundary(child: _AvailableJobCard(job: filtered[index])),
          ),
        );
      },
      loading: () => const SahayogListSkeleton(),
      error: (error, stackTrace) => SahayogErrorState.forError(
        error,
        fallback: 'Unable to load jobs right now.',
        onRetry: () => ref.invalidate(providerFeedJobsProvider(familyArg)),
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
      ref.invalidate(providerFeedJobsProvider);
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to send your offer. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = categoryLabelFor(ref, widget.job.categoryId);
    // Real distance/ETA from GET /jobs/{id}/route — only requested when the
    // job actually has coordinates, and silently omitted if it fails (e.g.
    // the provider hasn't set their own location yet).
    final hasCoords = widget.job.latitude != null && widget.job.longitude != null;
    final metaLine = hasCoords
        ? ref
              .watch(jobRouteProvider(widget.job.id))
              .maybeWhen(
                data: (route) =>
                    '${route.distanceKm.toStringAsFixed(1)} km · ~${route.estimatedTravelTimeMinutes} min',
                orElse: () => null,
              )
        : null;

    return SahayogJobCard(
      job: widget.job,
      categoryName: label.name,
      categorySlug: label.slug,
      metaLine: metaLine,
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => ProviderJobDetailScreen(job: widget.job))),
      trailingActions: Row(
        children: [
          Expanded(
            child: SahayogPrimaryButton(
              label: 'Accept',
              isLoading: _isSubmitting,
              onPressed: _accept,
              compact: true,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: SahayogSecondaryButton(
              label: 'Suggest Price',
              compact: true,
              onPressed: _isSubmitting ? null : _suggestPrice,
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
            return SahayogEmptyState(
              icon: Icons.inbox_outlined,
              title: 'Nothing here yet',
              message: showWorkActions
                  ? 'Work you take on will show up here.'
                  : 'Offers you send will show up here while you wait for a reply.',
            );
          }

          return ListView.separated(
            padding: AppSpacing.page.copyWith(
              top: AppSpacing.lg,
              bottom: AppSpacing.navBarClearance(context),
            ),
            itemCount: pairs.length,
            separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) {
              final (bid, job) = pairs[index];
              final label = categoryLabelFor(ref, job.categoryId);
              if (!showWorkActions) {
                return SahayogJobCard(
                  job: job,
                  categoryName: label.name,
                  categorySlug: label.slug,
                  trailingActions: Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 15, color: context.colors.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'You offered Rs. ${bid.amount} — waiting for the client',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return _AcceptedJobCard(job: job, agreedAmount: bid.amount);
            },
          );
        },
        loading: () => const SahayogListSkeleton(),
        error: (error, stackTrace) =>
            SahayogErrorState.forError(error, fallback: 'Unable to load jobs right now.'),
      ),
      loading: () => const SahayogListSkeleton(),
      error: (error, stackTrace) => SahayogErrorState.forError(
        error,
        fallback: 'Unable to load your offers.',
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to start work. Please try again.')));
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Job completed — coins on their way!')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to complete this job. Please try again.')));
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
            builder: (_) => ChatScreen(
              conversation: conversation,
              jobTitle: widget.job.title,
              job: widget.job,
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to open chat right now.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final theme = Theme.of(context);
    final label = categoryLabelFor(ref, job.categoryId);
    final contactAsync = job.status == 'COMPLETED' ? ref.watch(jobContactProvider(job.id)) : null;

    return SahayogJobCard(
      job: job,
      categoryName: label.name,
      categorySlug: label.slug,
      trailingActions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.handshake_outlined, size: 15, color: context.colors.textMuted),
              const SizedBox(width: 6),
              Text('Agreed price: Rs. ${widget.agreedAmount}', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          JobProgressIndicator(status: job.status),
          const SizedBox(height: AppSpacing.lg),
          // Both actions flex so a long label ("Mark Work Complete") can never
          // push the Chat button past the card edge on a narrow screen.
          Row(
            children: [
              if (job.status == 'ACCEPTED') ...[
                Expanded(
                  child: SahayogPrimaryButton(
                    label: 'Start Work',
                    isLoading: _isSubmitting,
                    onPressed: _startWork,
                    compact: true,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ] else if (job.status == 'IN_PROGRESS') ...[
                Expanded(
                  child: SahayogPrimaryButton(
                    label: 'Mark Work Complete',
                    isLoading: _isSubmitting,
                    onPressed: _completeWork,
                    compact: true,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: SahayogSecondaryButton(
                  label: 'Chat',
                  icon: job.status == 'COMPLETED' ? Icons.chat_bubble_outline_rounded : null,
                  onPressed: _openChat,
                  compact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(color: context.colors.surfaceSubtle, borderRadius: AppRadius.mdAll),
            child: Row(
              children: [
                Icon(
                  job.status == 'COMPLETED' ? Icons.phone_rounded : Icons.lock_outline_rounded,
                  size: 16,
                  color: job.status == 'COMPLETED' ? context.colors.primary : context.colors.textMuted,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: job.status != 'COMPLETED'
                      ? Text(
                          '🔒 Available after job completion',
                          style: TextStyle(color: context.colors.textMuted, fontSize: 12.5),
                        )
                      : contactAsync!.when(
                          data: (phone) => Text(
                            '📞 $phone',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: context.colors.primary,
                            ),
                          ),
                          loading: () => const SahayogSkeletonBox(width: 140, height: 13),
                          error: (error, stackTrace) =>
                              Text('Unable to load contact.', style: theme.textTheme.bodySmall),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
