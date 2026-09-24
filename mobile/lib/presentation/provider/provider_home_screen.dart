import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_illustrations.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_job_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_job_detail_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/provider/widgets/suggest_price_dialog.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';

/// "Find Work" — the Provider's job discovery feed, and nothing else.
///
/// Tracking jobs they have already acted on lives in its own bottom-nav
/// section (see ProviderJobsScreen). Discovery and progress used to share
/// one screen behind a four-way Jobs/Pending/Accepted/Completed strip,
/// which asked a provider to hold the whole state machine in their head
/// just to answer "what should I do next?".
class ProviderHomeScreen extends ConsumerStatefulWidget {
  const ProviderHomeScreen({super.key});

  @override
  ConsumerState<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends ConsumerState<ProviderHomeScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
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
                hintText: 'Search available jobs...',
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Padding(padding: AppSpacing.page, child: _MyServicesStrip()),
            const SizedBox(height: AppSpacing.sm),
            Expanded(child: _JobsFeed(query: _query)),
          ],
        ),
      ),
    );
  }
}

class _ProviderHeader extends ConsumerWidget {
  const _ProviderHeader();

  /// Greets by time of day — a small touch that makes the work feed feel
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
    // The dot comes from the server's unread summary for this account, so it
    // is right after a restart and never carries over from a previous login.
    final hasUnread = ref
        .watch(notificationSummaryProvider)
        .maybeWhen(data: (summary) => summary.hasUnread, orElse: () => false);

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
              Text('Jobs you can take', style: theme.textTheme.bodyMedium),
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

/// The provider's registered services, with a shortcut to change them.
///
/// Framed as a way to improve what surfaces first, never as a gate. A
/// provider who has chosen nothing still sees every open job below.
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
                      ? 'Add your services to see matching jobs first'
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
                child: Text(
                  categories.isEmpty ? 'Add' : 'Change',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          orElse: () => const SizedBox.shrink(),
        );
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

/// The feed itself.
///
/// Asks the server for jobs and shows what it sends back. It does not filter
/// by category and it does not filter by status: the backend already returns
/// only jobs that are open and not the caller's own, ranked with the
/// provider's registered services first. Filtering a list on the client that
/// the server shouldn't have sent is how an unset category turned into an
/// empty marketplace.
///
/// Pages beyond the first are fetched and held here as local, ephemeral UI
/// state — [providerFeedJobsProvider] itself always stays "page 1", so every
/// existing call site that invalidates it (pull-to-refresh, after suggesting
/// a price, after adding a service, etc.) keeps meaning exactly what it
/// always has: reload from the top. A new base page is detected by identity
/// (a fresh fetch always hands back a new list instance) and resets the
/// locally-held extra pages.
class _JobsFeed extends ConsumerStatefulWidget {
  const _JobsFeed({required this.query});

  final String query;

  @override
  ConsumerState<_JobsFeed> createState() => _JobsFeedState();
}

class _JobsFeedState extends ConsumerState<_JobsFeed> {
  final _scrollController = ScrollController();

  List<Job>? _lastBasePage;
  List<Job> _extraJobs = [];
  int _offset = 0;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  Object? _loadMoreError;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });
    try {
      final page = await ref
          .read(jobRepositoryProvider)
          .getJobs(limit: feedPageSize, offset: _offset);
      if (!mounted) return;
      final seenIds = {
        for (final job in _lastBasePage ?? const <Job>[]) job.id,
        for (final job in _extraJobs) job.id,
      };
      final newOnes = page.where((job) => !seenIds.contains(job.id));
      setState(() {
        _extraJobs = [..._extraJobs, ...newOnes];
        _offset += page.length;
        _hasMore = page.length >= feedPageSize;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingMore = false;
        _loadMoreError = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobsAsync = ref.watch(providerFeedJobsProvider);

    return jobsAsync.when(
      data: (basePage) {
        if (!identical(basePage, _lastBasePage)) {
          _lastBasePage = basePage;
          _extraJobs = [];
          _offset = basePage.length;
          _hasMore = basePage.length >= feedPageSize;
          _isLoadingMore = false;
          _loadMoreError = null;
        }

        final jobs = [...basePage, ..._extraJobs];
        final query = widget.query;
        final filtered = query.isEmpty
            ? jobs
            : jobs
                  .where(
                    (j) =>
                        j.title.toLowerCase().contains(query) ||
                        j.description.toLowerCase().contains(query),
                  )
                  .toList();

        if (filtered.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(providerFeedJobsProvider),
            child: ListView(
              children: [
                SizedBox(height: MediaQuery.of(context).size.height * 0.12),
                SahayogEmptyState(
                  icon: Icons.inbox_outlined,
                  illustration: query.isEmpty ? const JobsEmptyIllustration() : null,
                  title: query.isEmpty ? 'No jobs available' : 'No jobs match your search',
                  message: query.isEmpty
                      ? 'New jobs appear here as soon as clients post them. Pull down to refresh.'
                      : 'Try a different word, or clear the search to see everything.',
                ),
              ],
            ),
          );
        }

        final matching = filtered.where((j) => j.matchesMyServices).toList();
        final others = filtered.where((j) => !j.matchesMyServices).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(providerFeedJobsProvider);
            ref.invalidate(notificationSummaryProvider);
          },
          child: ListView(
            controller: _scrollController,
            padding: AppSpacing.page.copyWith(
              top: AppSpacing.md,
              bottom: AppSpacing.navBarClearance(context),
            ),
            children: [
              // Headings only when there is a real distinction to draw. With
              // no services registered every job is simply "open work", and
              // labelling that "other jobs" would imply something is missing.
              if (matching.isNotEmpty && others.isNotEmpty) ...[
                const _FeedHeading('Matches your services'),
                for (final job in matching) ...[
                  RepaintBoundary(child: _AvailableJobCard(job: job)),
                  const SizedBox(height: AppSpacing.md),
                ],
                const _FeedHeading('Other jobs nearby'),
                for (final job in others) ...[
                  RepaintBoundary(child: _AvailableJobCard(job: job)),
                  const SizedBox(height: AppSpacing.md),
                ],
              ] else
                for (final job in filtered) ...[
                  RepaintBoundary(child: _AvailableJobCard(job: job)),
                  const SizedBox(height: AppSpacing.md),
                ],
              _FeedFooter(
                isLoadingMore: _isLoadingMore,
                error: _loadMoreError,
                onRetry: _loadMore,
              ),
            ],
          ),
        );
      },
      loading: () => const SahayogListSkeleton(),
      error: (error, stackTrace) => SahayogErrorState.forError(
        error,
        fallback: 'Unable to load jobs right now.',
        onRetry: () => ref.invalidate(providerFeedJobsProvider),
      ),
    );
  }
}

/// The bottom-of-list affordance for loading further pages: a spinner while
/// a page is in flight, an inline retry if the last attempt failed, and
/// nothing at all once the feed is exhausted or there's simply nothing more
/// to fetch yet.
class _FeedFooter extends StatelessWidget {
  const _FeedFooter({required this.isLoadingMore, required this.error, required this.onRetry});

  final bool isLoadingMore;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Couldn\'t load more — tap to retry'),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _FeedHeading extends StatelessWidget {
  const _FeedHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: context.colors.textMuted,
        ),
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

  Future<void> _takeJob() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Take this job?'),
        // Says exactly what happens next, including that it is binding —
        // "Accept" alone left providers unsure whether they had committed.
        content: Text(
          'You will be hired for Rs. ${widget.job.offeredAmount} and can start straight away. '
          'The client will be told, and a chat will open between you.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not now')),
          SahayogPrimaryButton(
            label: 'Yes, take it',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSubmitting = true);
    try {
      // Repeat taps are safe: the backend returns the same acceptance rather
      // than creating a second one, and a job someone else already took
      // comes back as a conflict rather than a double booking.
      await ref.read(bidRepositoryProvider).acceptOffer(widget.job.id);
      _refreshLists();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("You're hired — find it under My Jobs.")),
        );
      }
    } catch (error) {
      _refreshLists();
      if (mounted) {
        // Don't assume "someone else took it" for every failure — that's
        // only true for the specific conflict the backend reports. A
        // network blip or a server error shown with that message sends the
        // provider to look for a different job that was never actually
        // gone. AppFailure.message is written for a person and safe to
        // render directly.
        final message = error is AppFailure
            ? error.message
            : 'Unable to take this job right now. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _suggestPrice() async {
    final suggestion = await showSuggestPriceDialog(context, widget.job);
    if (suggestion == null) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(bidRepositoryProvider).submitBid(
            jobId: widget.job.id,
            amount: suggestion.amount,
            note: suggestion.note,
          );
      _refreshLists();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Price sent. The client will reply — see My Jobs.')),
        );
      }
    } catch (error) {
      _refreshLists();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to send your price. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Whatever happened — success or failure — the lists are re-read from the
  /// server rather than patched locally, so a failure caused by a job having
  /// changed underneath us also corrects what is on screen.
  void _refreshLists() {
    ref.invalidate(providerFeedJobsProvider);
    ref.invalidate(myEngagementsProvider);
    ref.invalidate(jobDetailProvider(widget.job.id));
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
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ProviderJobDetailScreen(job: widget.job))),
      trailingActions: Row(
        children: [
          Expanded(
            child: SahayogPrimaryButton(
              label: 'Take this job',
              isLoading: _isSubmitting,
              onPressed: _isSubmitting ? null : _takeJob,
              compact: true,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: SahayogSecondaryButton(
              label: 'Suggest price',
              compact: true,
              onPressed: _isSubmitting ? null : _suggestPrice,
            ),
          ),
        ],
      ),
    );
  }
}
