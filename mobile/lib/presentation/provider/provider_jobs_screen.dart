import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/common/job_progress_indicator.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_unread_dot.dart';
import 'package:sahayog_mobile/presentation/jobs/contact_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

/// "My Jobs" — everything the provider has already acted on.
///
/// Three groups, named after what the provider is waiting for rather than
/// after backend states:
///
/// * **Waiting for a reply** — offers they have sent; the client has to move.
/// * **My work** — jobs that are theirs, from "hired" through "waiting to be
///   paid". Everything here has an action they can take.
/// * **Finished** — paid and closed, plus jobs that went to someone else.
///
/// The old Pending/Accepted/Completed strip sat inside the discovery screen
/// and split by backend status, so "I sent a price" and "I'm owed money"
/// landed in unrelated tabs. Grouping by *who has to do something next* is
/// what makes this readable without knowing the state machine.
class ProviderJobsScreen extends ConsumerStatefulWidget {
  const ProviderJobsScreen({super.key});

  @override
  ConsumerState<ProviderJobsScreen> createState() => _ProviderJobsScreenState();
}

class _ProviderJobsScreenState extends ConsumerState<ProviderJobsScreen> {
  int _tab = 0;

  static const _labels = ['Waiting', 'My work', 'Finished'];

  static const _groups = <Set<EngagementStage>>[
    {EngagementStage.offerSent},
    {
      EngagementStage.hired,
      EngagementStage.working,
      EngagementStage.awaitingPayment,
      // Still unresolved, not finished — a disputed job stays visible where
      // there is something to keep an eye on, not tucked in with the ones
      // that are actually done.
      EngagementStage.disputed,
    },
    {EngagementStage.closed, EngagementStage.notSelected},
  ];

  static const _emptyCopy = [
    (
      'No offers waiting',
      'Prices you suggest to clients show up here until they reply.',
    ),
    (
      'No jobs to do right now',
      'Jobs you take, or offers a client accepts, appear here with what to do next.',
    ),
    ('Nothing finished yet', 'Jobs you have completed and been paid for are kept here.'),
  ];

  @override
  Widget build(BuildContext context) {
    final engagementsAsync = ref.watch(myEngagementsProvider);
    final isRoot = !Navigator.of(context).canPop();

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(
              title: 'My Jobs',
              subtitle: 'Work you have taken or offered on',
              showBack: !isRoot,
            ),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.sm),
              child: SahayogSegmentedTabs(
                labels: _labels,
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: engagementsAsync.when(
                data: (engagements) {
                  final rows =
                      engagements.where((e) => _groups[_tab].contains(e.stage)).toList();
                  if (rows.isEmpty) {
                    final (title, message) = _emptyCopy[_tab];
                    return SahayogEmptyState(
                      icon: Icons.work_outline_rounded,
                      title: title,
                      message: message,
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(myEngagementsProvider);
                      ref.invalidate(notificationSummaryProvider);
                    },
                    child: ListView.separated(
                      padding: AppSpacing.page.copyWith(
                        top: AppSpacing.md,
                        bottom: AppSpacing.navBarClearance(context),
                      ),
                      itemCount: rows.length,
                      separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) =>
                          RepaintBoundary(child: _EngagementCard(engagement: rows[index])),
                    ),
                  );
                },
                loading: () => const SahayogListSkeleton(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load your jobs.',
                  onRetry: () => ref.invalidate(myEngagementsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One job the provider is involved in: what stage it is at, what it pays,
/// and the single next thing to do.
class _EngagementCard extends ConsumerStatefulWidget {
  const _EngagementCard({required this.engagement});

  final JobEngagement engagement;

  @override
  ConsumerState<_EngagementCard> createState() => _EngagementCardState();
}

class _EngagementCardState extends ConsumerState<_EngagementCard> {
  bool _isSubmitting = false;

  Job get _job => widget.engagement.job;

  /// Every action re-reads the lists from the server afterwards, success or
  /// failure. A failure usually means the job changed underneath this
  /// screen, so refreshing is exactly what should happen.
  void _refresh() {
    ref.invalidate(myEngagementsProvider);
    ref.invalidate(jobDetailProvider(_job.id));
    ref.invalidate(notificationSummaryProvider);
  }

  Future<void> _run(Future<void> Function() action, {String? successMessage}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await action();
      _refresh();
      if (mounted && successMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      _refresh();
      if (mounted) {
        // A lifecycle action can fail for a specific, real reason (the
        // wrong stage to confirm payment at, a settlement already
        // disputed) — show that instead of a fixed guess, still followed
        // by the refresh so the screen reflects the truth either way.
        final message = error is AppFailure
            ? error.message
            : "That didn't go through. We've refreshed this job — please check it.";
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _startWork() =>
      _run(() => ref.read(jobLifecycleActionsProvider).startWork(_job.id),
          successMessage: 'Marked as started.');

  Future<void> _completeWork() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finished the work?'),
        // Corrects the old copy, which claimed this ended the job.
        content: const Text(
          'This tells the client the work is done so they can pay you. '
          'The job stays open until you confirm you have been paid.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not yet')),
          SahayogPrimaryButton(
            label: "Yes, it's finished",
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () async {
        await ref.read(jobLifecycleActionsProvider).completeWork(_job.id);
        ref.invalidate(coinWalletProvider);
      },
      successMessage: 'Client notified. Confirm here once they pay you.',
    );
  }

  Future<void> _confirmPayment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Payment received?'),
        content: Text(
          'Confirm you have received Rs. ${widget.engagement.amount} for this job. '
          'This closes the job for both of you and cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not yet')),
          SahayogPrimaryButton(
            label: 'Yes, I was paid',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // Repeat confirmations are safe — the backend keeps one payment record
    // per job — so this button never needs to guard against itself. Closing
    // the job also needs the client's own "Job Done" confirmation: if that
    // has already landed, this call is the one that closes it; if not, this
    // side is done and the job waits on the client.
    final willClose = _job.jobDoneConfirmed;
    await _run(
      () => ref.read(jobLifecycleActionsProvider).confirmPaymentReceived(_job.id),
      successMessage: willClose
          ? 'Payment confirmed. This job is now closed.'
          : 'Confirmed on your end. Waiting for the client to confirm they paid you.',
    );
  }

  Future<void> _raiseDispute() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Raise a dispute?'),
        content: const Text(
          "Use this only if what the client confirmed doesn't match what actually happened. "
          'An admin will review the chat and decide — this cannot be undone by either of you.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not now')),
          SahayogDestructiveButton(
            label: 'Raise dispute',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () => ref.read(jobLifecycleActionsProvider).raiseDispute(_job.id),
      successMessage: 'Dispute raised. An admin will review this job.',
    );
  }

  Future<void> _withdrawOffer() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw this offer?'),
        content: Text(
          'The client will be told your Rs. ${widget.engagement.myOffer.amount} offer is off the table. '
          'You can send a new price later if the job is still open.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep it')),
          SahayogDestructiveButton(
            label: 'Withdraw',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () => ref
          .read(bidRepositoryProvider)
          .withdrawBid(jobId: _job.id, bidId: widget.engagement.myOffer.id),
      successMessage: 'Offer withdrawn.',
    );
  }

  Future<void> _openChat() async {
    try {
      final conversation = await ref.read(chatRepositoryProvider).getConversationForJob(_job.id);
      if (conversation == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(conversation: conversation, jobTitle: _job.title, job: _job),
        ),
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to open chat right now.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  /// The one thing to do next at this stage — a single primary button rather
  /// than a row of choices, so there is never a question of which to press.
  Widget? _primaryAction() {
    switch (widget.engagement.stage) {
      case EngagementStage.hired:
        return SahayogPrimaryButton(
          label: 'Start work',
          isLoading: _isSubmitting,
          onPressed: _isSubmitting ? null : _startWork,
          compact: true,
        );
      case EngagementStage.working:
        return SahayogPrimaryButton(
          label: 'Work is finished',
          isLoading: _isSubmitting,
          onPressed: _isSubmitting ? null : _completeWork,
          compact: true,
        );
      case EngagementStage.awaitingPayment:
        // Already confirmed on this side — nothing left to tap until the
        // client confirms too, and re-tapping would just be a no-op.
        if (_job.paymentReceivedConfirmed) return null;
        return SahayogPrimaryButton(
          label: 'Payment received',
          isLoading: _isSubmitting,
          onPressed: _isSubmitting ? null : _confirmPayment,
          compact: true,
        );
      case EngagementStage.disputed:
        return null;
      case EngagementStage.offerSent:
        return SahayogSecondaryButton(
          label: 'Withdraw offer',
          isLoading: _isSubmitting,
          onPressed: _isSubmitting ? null : _withdrawOffer,
          compact: true,
        );
      case EngagementStage.notSelected:
      case EngagementStage.closed:
        return null;
    }
  }

  /// One line saying what is happening and who has to move next.
  String _statusLine() {
    switch (widget.engagement.stage) {
      case EngagementStage.offerSent:
        return 'You offered Rs. ${widget.engagement.myOffer.amount} — waiting for the client to reply.';
      case EngagementStage.notSelected:
        return 'The client chose someone else for this job.';
      case EngagementStage.hired:
        return "You're hired. Start when you're ready.";
      case EngagementStage.working:
        return "You're working on this. Mark it finished when the work is done.";
      case EngagementStage.awaitingPayment:
        return _job.paymentReceivedConfirmed
            ? 'You confirmed payment. Waiting for the client to confirm too.'
            : 'Work finished. Confirm here once the client has paid you.';
      case EngagementStage.disputed:
        return 'Under review — an admin will decide how this settles.';
      case EngagementStage.closed:
        return 'Paid and closed.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stage = widget.engagement.stage;
    final isMine = stage != EngagementStage.offerSent && stage != EngagementStage.notSelected;
    final action = _primaryAction();
    final contactAsync =
        (_job.status == 'COMPLETED' || _job.status == 'CLOSED') ? ref.watch(jobContactProvider(_job.id)) : null;

    return AppSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_job.title, style: theme.textTheme.titleMedium, maxLines: 2),
                    const SizedBox(height: 3),
                    Text(stage.label, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SahayogUnreadBadge(jobId: _job.id),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(Icons.handshake_outlined, size: 15, color: context.colors.textMuted),
              const SizedBox(width: 6),
              Text(
                // The agreed price once there is one, and what they asked for
                // while there isn't. Never the client's original number on a
                // job that settled at a different one.
                _job.isSettled
                    ? 'Agreed price: Rs. ${widget.engagement.amount}'
                    : 'Your price: Rs. ${widget.engagement.myOffer.amount}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          if (widget.engagement.myOffer.note != null) ...[
            const SizedBox(height: 4),
            Text(
              'Your reason: “${widget.engagement.myOffer.note}”',
              style: theme.textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          // DISPUTED and CANCELLED aren't on the rail's four steps — showing
          // it for them would misleadingly highlight "Hired" as current.
          if (isMine && _job.status != 'DISPUTED' && _job.status != 'CANCELLED') ...[
            const SizedBox(height: AppSpacing.lg),
            JobProgressIndicator(status: _job.status),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(_statusLine(), style: theme.textTheme.bodySmall),
          if (isMine && _job.client != null) ...[
            const SizedBox(height: AppSpacing.md),
            SahayogPersonLine(
              participant: _job.client,
              subtitle: 'Client',
              avatarSize: 34,
            ),
          ],
          // Where the client actually pinned the job — hidden until this
          // provider is genuinely hired for it (offerSent/notSelected never
          // reach `isMine`), same location the client set from their own
          // request screen. Previously only shown on the pre-hire browsing
          // screen (ProviderJobDetailScreen), so it vanished the moment a
          // provider was actually hired — exactly when they need it most.
          if (isMine && _job.latitude != null && _job.longitude != null) ...[
            const SizedBox(height: AppSpacing.md),
            SahayogMapCard(
              latitude: _job.latitude!,
              longitude: _job.longitude!,
              height: 140,
              caption: ref.watch(jobRouteProvider(_job.id)).when(
                    data: (route) =>
                        '${route.distanceKm.toStringAsFixed(1)} km away · Approx. ${route.estimatedTravelTimeMinutes} min',
                    loading: () => 'Calculating distance...',
                    error: (error, stackTrace) =>
                        _job.address ?? 'Set your location in Profile to see distance',
                  ),
            ),
          ],
          if (action != null || isMine) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                if (action != null) ...[
                  Expanded(child: action),
                  const SizedBox(width: AppSpacing.md),
                ],
                if (isMine)
                  Expanded(
                    child: SahayogSecondaryButton(
                      label: 'Message client',
                      compact: true,
                      onPressed: _openChat,
                    ),
                  ),
              ],
            ),
          ],
          // Only legal while the job is COMPLETED — once it is CLOSED there
          // is nothing left to contest, and once it is already DISPUTED an
          // admin, not a second dispute, is what moves it on.
          if (stage == EngagementStage.awaitingPayment) ...[
            const SizedBox(height: AppSpacing.sm),
            SahayogSecondaryButton(
              label: 'Raise a dispute',
              compact: true,
              onPressed: _isSubmitting ? null : _raiseDispute,
            ),
          ],
          if (contactAsync != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration:
                  BoxDecoration(color: context.colors.surfaceSubtle, borderRadius: AppRadius.mdAll),
              child: Row(
                children: [
                  Icon(Icons.phone_rounded, size: 16, color: context.colors.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: contactAsync.when(
                      data: (phone) => Text(
                        phone,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: context.colors.primary,
                        ),
                      ),
                      loading: () => const SahayogSkeletonBox(width: 140, height: 13),
                      error: (error, stackTrace) =>
                          Text('Phone number unavailable.', style: theme.textTheme.bodySmall),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
