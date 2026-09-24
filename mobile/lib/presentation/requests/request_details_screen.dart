import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/job_progress_indicator.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_attachment_gallery.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_detail_section.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/requests/edit_request_screen.dart';

const _liveStatuses = {'ACCEPTED', 'IN_PROGRESS', 'COMPLETED', 'DISPUTED', 'CLOSED'};

/// Statuses still open for negotiation — editable, and free to cancel.
/// Mirrors the backend's own `job_service.EDITABLE_STATUSES` exactly.
const _editableStatuses = {'DRAFT', 'PUBLISHED', 'BIDS_RECEIVED'};

/// Everything up to (not including) COMPLETED — cancel is legal here, per
/// `job_service.cancel_job`. Once the work is actually finished, backing out
/// is a dispute's territory, not a cancel's.
const _cancellableStatuses = {'DRAFT', 'PUBLISHED', 'BIDS_RECEIVED', 'ACCEPTED', 'IN_PROGRESS'};

/// The Client's view of one of their own requests: where it stands, what
/// they asked for, and the offers that have come in.
class RequestDetailsScreen extends ConsumerStatefulWidget {
  const RequestDetailsScreen({super.key, required this.job});

  /// The job as the list had it. Only a starting point — the screen reads
  /// the job from the server, because everything it offers to do depends on
  /// the job's *current* state, not the state it was in when the list was
  /// built.
  final Job job;

  @override
  ConsumerState<RequestDetailsScreen> createState() => _RequestDetailsScreenState();
}

class _RequestDetailsScreenState extends ConsumerState<RequestDetailsScreen> {
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    // Opening the request is what "the client has seen these updates" means,
    // so the dot for this job clears here — server-side, not by hiding it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) markJobUpdatesRead(ref, widget.job.id);
    });
  }

  void _refresh() {
    ref.invalidate(jobDetailProvider(widget.job.id));
    ref.invalidate(myJobsProvider);
  }

  Future<void> _delete(Job job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this request?'),
        content: const Text(
          'It was never posted, so nothing is lost by deleting it. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep it')),
          SahayogDestructiveButton(label: 'Delete', onPressed: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(jobRepositoryProvider).deleteJob(job.id);
      ref.invalidate(myJobsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request deleted.')));
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to delete this request. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _cancel(Job job) async {
    final reasonRequired = job.isSettled;
    final reasonController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this request?'),
        content: SingleChildScrollView(
          child: Form(
            key: dialogFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reasonRequired
                      ? 'A provider is already hired for this. Tell them why you are cancelling.'
                      : 'Providers who offered on this will be told it was cancelled.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: reasonRequired ? 'Reason (required)' : 'Reason (optional)',
                  controller: reasonController,
                  maxLines: 2,
                  validator: reasonRequired
                      ? (value) => (value == null || value.trim().isEmpty) ? 'A reason is required' : null
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Never mind')),
          SahayogDestructiveButton(
            label: 'Cancel request',
            onPressed: () {
              if (dialogFormKey.currentState!.validate()) Navigator.of(context).pop(true);
            },
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final reason = reasonController.text.trim();
    setState(() => _isBusy = true);
    try {
      await ref.read(jobRepositoryProvider).cancelJob(jobId: job.id, reason: reason.isEmpty ? null : reason);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request cancelled.')));
      }
    } catch (error) {
      _refresh();
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to cancel this request. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _edit(Job job) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditRequestScreen(job: job)));
    _refresh();
  }

  List<Widget>? _actions(Job job) {
    final canDelete = job.status == 'DRAFT';
    final canEdit = _editableStatuses.contains(job.status);
    final canCancel = _cancellableStatuses.contains(job.status);
    if (!canDelete && !canEdit && !canCancel) return null;

    return [
      PopupMenuButton<String>(
        enabled: !_isBusy,
        icon: Icon(Icons.more_vert_rounded, color: context.colors.textPrimary),
        onSelected: (value) {
          switch (value) {
            case 'edit':
              _edit(job);
            case 'cancel':
              _cancel(job);
            case 'delete':
              _delete(job);
          }
        },
        itemBuilder: (context) => [
          if (canEdit) const PopupMenuItem(value: 'edit', child: Text('Edit request')),
          if (canCancel) const PopupMenuItem(value: 'cancel', child: Text('Cancel request')),
          if (canDelete) const PopupMenuItem(value: 'delete', child: Text('Delete request')),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final job = ref
        .watch(jobDetailProvider(widget.job.id))
        .maybeWhen(data: (value) => value, orElse: () => widget.job);
    final bidsAsync = ref.watch(jobBidsProvider(job.id));
    final attachmentsAsync = ref.watch(jobAttachmentsProvider(job.id));

    Category? category;
    for (final c
        in ref.watch(categoriesProvider).maybeWhen(data: (c) => c, orElse: () => const <Category>[])) {
      if (c.id == job.categoryId) category = c;
    }

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(title: 'Request details', actions: _actions(job)),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(jobDetailProvider(job.id));
                  ref.invalidate(jobBidsProvider(job.id));
                },
                child: ListView(
                  padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                  children: [
                    _JobHeaderRow(job: job, category: category),
                    const SizedBox(height: AppSpacing.xl),
                    _PriceSection(job: job),
                    if (_liveStatuses.contains(job.status)) ...[
                      const SizedBox(height: AppSpacing.xl),
                      _StatusCard(job: job),
                    ],
                    if (job.description.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xl),
                      SahayogDetailSection(
                        label: 'What you asked for',
                        child: Text(job.description, style: theme.textTheme.bodyLarge),
                      ),
                    ],
                    if (job.latitude != null && job.longitude != null) ...[
                      const SizedBox(height: AppSpacing.xl),
                      SahayogDetailSection(
                        label: 'Where the work is',
                        child: SahayogMapCard(
                          latitude: job.latitude!,
                          longitude: job.longitude!,
                          caption: job.address,
                        ),
                      ),
                    ],
                    attachmentsAsync.maybeWhen(
                      data: (attachments) => Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xl),
                        child: _ClientPhotosSection(jobId: job.id, attachments: attachments),
                      ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    bidsAsync.when(
                      data: (bids) => _OffersSection(job: job, bids: bids),
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                        child: SahayogLoadingState(),
                      ),
                      error: (error, stackTrace) =>
                          Text('Unable to load offers.', style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The category icon, category label, title, and status chip — the first
/// thing on the screen, and what identifies the job at a glance.
class _JobHeaderRow extends StatelessWidget {
  const _JobHeaderRow({required this.job, required this.category});

  final Job job;
  final Category? category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.mdAll),
          child: Icon(iconForCategorySlug(category?.slug ?? ''), color: context.colors.primary, size: 23),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (category != null)
                Text(
                  category!.name,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              Text(job.title, style: theme.textTheme.headlineSmall),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SahayogStatusChip(status: job.status),
      ],
    );
  }
}

/// What this job costs — the agreed price once there is one, and what was
/// originally asked for otherwise. Once an offer is accepted, the price
/// that matters is the one that was agreed; showing the original asking
/// price there is what made an accepted counter-offer look as though
/// nothing had been renegotiated.
class _PriceSection extends StatelessWidget {
  const _PriceSection({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SahayogPriceBlock(
          label: job.isSettled ? 'Agreed price' : 'You are offering',
          amount: job.effectiveAmount,
        ),
        if (job.isSettled && job.agreedAmount != job.offeredAmount) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'You originally offered Rs. ${job.offeredAmount}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// The progress rail, a one-line status explanation, who's doing the job,
/// and whatever action the client can take at this stage — everything that
/// changes as the job moves through its lifecycle, in one card.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      child: Column(
        children: [
          // DISPUTED isn't on the rail's four steps — showing it would
          // misleadingly highlight "Hired".
          if (job.status != 'DISPUTED') ...[
            JobProgressIndicator(status: job.status),
            const SizedBox(height: AppSpacing.lg),
          ],
          _WhatHappensNext(job: job),
          if (job.acceptedProvider != null) ...[
            const SizedBox(height: AppSpacing.lg),
            SahayogPersonLine(
              participant: job.acceptedProvider,
              subtitle: 'Doing this job',
              avatarSize: 38,
            ),
          ],
          if (job.status == 'COMPLETED') _SettlementActions(job: job),
          if (job.status == 'CLOSED') _RateProviderAction(job: job),
          _ChatRow(job: job),
        ],
      ),
    );
  }
}

/// One plain sentence saying what the client should expect next.
///
/// It exists mainly for the awaiting-payment step, which is the one people
/// misread: the work is finished, but the job is not over until the provider
/// confirms they have been paid.
class _WhatHappensNext extends StatelessWidget {
  const _WhatHappensNext({required this.job});

  final Job job;

  String get _message {
    switch (job.status) {
      case 'ACCEPTED':
        return 'A provider has taken this job. They will tell you when they start.';
      case 'IN_PROGRESS':
        return 'Work is underway. You can message the provider any time.';
      case 'COMPLETED':
        return job.jobDoneConfirmed
            ? "You confirmed the job is done. This closes once the provider confirms they've been paid."
            : 'The provider says the work is finished. Pay them directly, then confirm below — '
                'the job closes once you both have.';
      case 'DISPUTED':
        return "This job is under review. An admin will look at what happened and decide how it's settled.";
      case 'CLOSED':
        return 'The provider confirmed they were paid. This job is finished.';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = _message;
    if (message.isEmpty) return const SizedBox.shrink();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          job.status == 'CLOSED'
              ? Icons.verified_outlined
              : job.status == 'DISPUTED'
              ? Icons.gavel_outlined
              : Icons.info_outline_rounded,
          size: 16,
          color: context.colors.textMuted,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
      ],
    );
  }
}

/// The client's half of the Dual-Handshake settlement, once the provider
/// says the work is finished: confirm the job is done, or dispute it.
class _SettlementActions extends ConsumerStatefulWidget {
  const _SettlementActions({required this.job});

  final Job job;

  @override
  ConsumerState<_SettlementActions> createState() => _SettlementActionsState();
}

class _SettlementActionsState extends ConsumerState<_SettlementActions> {
  bool _isSubmitting = false;

  void _refresh() {
    ref.invalidate(jobDetailProvider(widget.job.id));
    ref.invalidate(myJobsProvider);
  }

  Future<void> _run(Future<void> Function() action, {required String successMessage}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await action();
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      _refresh();
      if (mounted) {
        final message = error is AppFailure ? error.message : "That didn't go through. Please try again.";
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // Bare one-tap, no confirmation dialog — mirrors the provider's own
  // "Payment received" action exactly (decided 2026-09-14). Repeat taps are
  // safe: the backend keeps one confirmation per side.
  Future<void> _confirmJobDone() async {
    final willClose = widget.job.paymentReceivedConfirmed;
    await _run(
      () => ref.read(jobLifecycleActionsProvider).confirmJobDone(widget.job.id),
      successMessage: willClose
          ? 'Confirmed. This job is now closed.'
          : "Confirmed on your end. Waiting for the provider to confirm they've been paid.",
    );
  }

  Future<void> _raiseDispute() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Raise a dispute?'),
        content: const Text(
          "Use this only if what's been confirmed doesn't match what actually happened. "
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
      () => ref.read(jobLifecycleActionsProvider).raiseDispute(widget.job.id),
      successMessage: 'Dispute raised. An admin will review this job.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        children: [
          if (!widget.job.jobDoneConfirmed)
            SahayogPrimaryButton(
              label: "Job done, I've paid",
              isLoading: _isSubmitting,
              onPressed: _isSubmitting ? null : _confirmJobDone,
              compact: true,
            ),
          const SizedBox(height: AppSpacing.sm),
          SahayogSecondaryButton(
            label: 'Raise a dispute',
            compact: true,
            onPressed: _isSubmitting ? null : _raiseDispute,
          ),
        ],
      ),
    );
  }
}

/// The client's one-time star rating of the provider, once the job has
/// actually CLOSED. Tapping a star submits immediately — same bare
/// one-tap spirit as [_SettlementActions], just picking 1 of 5 instead of
/// a single action. Once rated, shows what was given instead of the picker.
class _RateProviderAction extends ConsumerStatefulWidget {
  const _RateProviderAction({required this.job});

  final Job job;

  @override
  ConsumerState<_RateProviderAction> createState() => _RateProviderActionState();
}

class _RateProviderActionState extends ConsumerState<_RateProviderAction> {
  bool _isSubmitting = false;

  Future<void> _rate(int stars) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await ref.read(jobLifecycleActionsProvider).rateProvider(widget.job.id, stars);
      ref.invalidate(jobDetailProvider(widget.job.id));
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : "That didn't go through. Please try again.";
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rated = widget.job.ratingStars;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rated == null ? 'Rate the provider' : 'You rated this provider',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: List.generate(5, (i) {
                final starIndex = i + 1;
                final filled = rated != null && starIndex <= rated;
                return IconButton(
                  padding: EdgeInsets.zero,
                  onPressed: rated != null || _isSubmitting ? null : () => _rate(starIndex),
                  icon: Icon(
                    filled ? Icons.star_rounded : Icons.star_border_rounded,
                    color: context.colors.coin,
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatRow extends ConsumerWidget {
  const _ChatRow({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(jobConversationProvider(job.id))
        .maybeWhen(
          data: (conversation) => conversation == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.lg),
                  child: SahayogSecondaryButton(
                    label: conversation.otherParticipant == null
                        ? 'Message provider'
                        : 'Message ${conversation.otherParticipant!.fullName.split(' ').first}',
                    icon: Icons.chat_bubble_outline_rounded,
                    compact: true,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(conversation: conversation, jobTitle: job.title, job: job),
                      ),
                    ),
                  ),
                ),
          orElse: () => const SizedBox.shrink(),
        );
  }
}

/// The client's own photos on this request: the existing gallery plus an
/// "Add photo" action. Upload is client-only — the backend rejects it from
/// anyone else — so this section only ever appears on the client's view.
class _ClientPhotosSection extends ConsumerStatefulWidget {
  const _ClientPhotosSection({required this.jobId, required this.attachments});

  final String jobId;
  final List<JobAttachment> attachments;

  @override
  ConsumerState<_ClientPhotosSection> createState() => _ClientPhotosSectionState();
}

class _ClientPhotosSectionState extends ConsumerState<_ClientPhotosSection> {
  bool _isUploading = false;

  Future<void> _addPhoto() async {
    final picked = await pickAttachmentSource(context);
    if (picked == null || !mounted) return;

    setState(() => _isUploading = true);
    try {
      final bytes = await picked.readAsBytes();
      await ref.read(jobAttachmentRepositoryProvider).createAttachment(
            jobId: widget.jobId,
            bytes: bytes,
            fileName: picked.name,
            mimeType: picked.mimeType ?? 'image/jpeg',
          );
      ref.invalidate(jobAttachmentsProvider(widget.jobId));
    } catch (error) {
      if (mounted) {
        // AppFailure.message is written for a person and safe to render
        // directly — the backend's own validation reasons (wrong file
        // type, too large, too many photos) are specific and actionable,
        // so surface them rather than a generic "try again".
        final message = error is AppFailure ? error.message : 'Unable to attach that photo. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SahayogDetailSection(
      label: 'Photos',
      action: TextButton(
        onPressed: _isUploading ? null : _addPhoto,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          minimumSize: const Size(48, 44),
        ),
        child: _isUploading
            ? SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: context.colors.primary),
              )
            : Text(
                'Add photo',
                style: TextStyle(color: context.colors.primary, fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
      ),
      child: SahayogAttachmentGallery(attachments: widget.attachments),
    );
  }
}

/// The offers on this request, and what the client can do about them.
class _OffersSection extends StatelessWidget {
  const _OffersSection({required this.job, required this.bids});

  final Job job;
  final List<Bid> bids;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Retired offers — a provider's earlier price, or one that lost — are
    // kept but pushed below, so the list reads as "what you can act on" with
    // the history still available underneath.
    final live = bids.where((b) => b.isLive).toList();
    final past = bids.where((b) => !b.isLive).toList();
    final accepted = bids.where((b) => b.status == 'ACCEPTED').toList();

    if (bids.isEmpty) {
      return SahayogDetailSection(
        label: 'Offers',
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(color: context.colors.primarySoft, borderRadius: AppRadius.lgAll),
          child: Column(
            children: [
              Icon(Icons.hourglass_empty_rounded, color: context.colors.textMuted, size: 24),
              const SizedBox(height: AppSpacing.sm),
              Text('No offers yet', style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(
                'Providers nearby will respond soon. You will be told as soon as one does.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SahayogDetailSection(
      label: live.isEmpty
          ? (accepted.isEmpty ? 'Offers' : 'Accepted offer')
          : 'Offers to review (${live.length})',
      child: Column(
        children: [
          for (final bid in [...live, ...past]) ...[
            _OfferTile(job: job, bid: bid),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}

/// What a client sees about the provider the moment they're deciding
/// whether to accept an offer: their rating — explicitly "No ratings yet"
/// rather than showing nothing, so its absence reads as a fact rather than
/// a missing feature — how many jobs they've completed, and how long
/// they've been on Sahayog.
class _ProviderStatsLine extends StatelessWidget {
  const _ProviderStatsLine({required this.provider});

  final Participant provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme.bodySmall?.copyWith(color: context.colors.textMuted);
    final trailing = [provider.jobsDoneLabel, provider.tenureLabel].whereType<String>().join(' · ');

    return Row(
      children: [
        // A real star row, not just a number, exactly where it matters
        // most: this is the moment a client is comparing providers to
        // decide who to hire.
        provider.ratingCount == 0
            ? Text('No ratings yet', style: theme)
            : SahayogStarRow(
                rating: provider.ratingAvg!,
                size: 12,
                label: '${provider.ratingAvg} (${provider.ratingCount})',
              ),
        if (trailing.isNotEmpty) ...[
          Text(' · ', style: theme),
          Expanded(child: Text(trailing, style: theme, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ],
    );
  }
}

class _OfferTile extends ConsumerStatefulWidget {
  const _OfferTile({required this.job, required this.bid});

  final Job job;
  final Bid bid;

  @override
  ConsumerState<_OfferTile> createState() => _OfferTileState();
}

class _OfferTileState extends ConsumerState<_OfferTile> {
  bool _isSubmitting = false;

  Future<void> _respond(Future<Bid> Function() action, {required String successMessage}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await action();
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      // Almost always means the offer moved on — the provider revised it, or
      // withdrew by taking the job elsewhere. Refresh so the screen shows
      // what is actually true rather than repeating a stale choice.
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This offer has changed. We have refreshed it — please look again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _refresh() {
    ref.invalidate(jobBidsProvider(widget.job.id));
    ref.invalidate(jobDetailProvider(widget.job.id));
    ref.invalidate(jobConversationProvider(widget.job.id));
    ref.invalidate(myJobsProvider);
    ref.invalidate(notificationSummaryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bid = widget.bid;
    final canRespond = bid.isLive && widget.job.isOpenForOffers;
    final isCounter = bid.amount != widget.job.offeredAmount;

    return AppSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bid.provider == null
                  ? const SahayogAvatar.loading(size: 36)
                  : SahayogAvatar(participant: bid.provider, size: 36),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bid.provider?.fullName ?? 'A provider',
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      isCounter ? 'Wants a different price' : 'Happy with your price',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (bid.provider != null) ...[
                      const SizedBox(height: 2),
                      _ProviderStatsLine(provider: bid.provider!),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SahayogStatusChip(status: bid.status, compact: true),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Rs. ${bid.amount}',
                style: theme.textTheme.titleMedium?.copyWith(color: context.colors.primary),
              ),
              if (isCounter) ...[
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    'you offered Rs. ${widget.job.offeredAmount}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
          // The provider's reason, stored with the offer by the backend, so
          // it is still here after a refresh or a re-login and is never lost
          // to local state.
          if (bid.note != null && bid.note!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: context.colors.surfaceSubtle,
                borderRadius: AppRadius.mdAll,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Why this price',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: context.colors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(bid.note!, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          if (canRespond) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, color: context.colors.borderSoft),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: SahayogPrimaryButton(
                    // Names the consequence and the number, so accepting is
                    // never a guess about what is being agreed to.
                    label: 'Accept Rs. ${bid.amount}',
                    compact: true,
                    isLoading: _isSubmitting,
                    onPressed: _isSubmitting
                        ? null
                        : () => _respond(
                              () => ref
                                  .read(bidRepositoryProvider)
                                  .acceptBid(jobId: widget.job.id, bidId: bid.id),
                              successMessage:
                                  'Hired at Rs. ${bid.amount}. You can message each other now.',
                            ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: SahayogSecondaryButton(
                    label: 'Decline',
                    compact: true,
                    onPressed: _isSubmitting
                        ? null
                        : () => _respond(
                              () => ref
                                  .read(bidRepositoryProvider)
                                  .rejectBid(jobId: widget.job.id, bidId: bid.id),
                              successMessage: 'Offer declined. Your request stays open.',
                            ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
