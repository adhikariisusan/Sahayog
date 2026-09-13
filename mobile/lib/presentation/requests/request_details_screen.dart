import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';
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
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';

const _liveStatuses = {'ACCEPTED', 'IN_PROGRESS', 'COMPLETED', 'CLOSED'};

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
  @override
  void initState() {
    super.initState();
    // Opening the request is what "the client has seen these updates" means,
    // so the dot for this job clears here — server-side, not by hiding it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) markJobUpdatesRead(ref, widget.job.id);
    });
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
            const SahayogAppBar(title: 'Request details'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(jobDetailProvider(job.id));
                  ref.invalidate(jobBidsProvider(job.id));
                },
                child: ListView(
                  padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration:
                              BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.mdAll),
                          child: Icon(
                            iconForCategorySlug(category?.slug ?? ''),
                            color: context.colors.primary,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (category != null)
                                Text(
                                  category.name,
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
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    // Once an offer is accepted, the price that matters is the
                    // one that was agreed. Showing what they originally asked
                    // for here is what made an accepted counter-offer look as
                    // though nothing had been renegotiated.
                    SahayogPriceBlock(
                      label: job.isSettled ? 'Agreed price' : 'You are offering',
                      amount: job.effectiveAmount,
                    ),
                    if (job.isSettled && job.agreedAmount != job.offeredAmount) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'You originally offered Rs. ${job.offeredAmount}.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    if (_liveStatuses.contains(job.status)) ...[
                      const SizedBox(height: AppSpacing.xl),
                      AppSurface(
                        child: Column(
                          children: [
                            JobProgressIndicator(status: job.status),
                            const SizedBox(height: AppSpacing.lg),
                            _WhatHappensNext(job: job),
                            if (job.acceptedProvider != null) ...[
                              const SizedBox(height: AppSpacing.lg),
                              SahayogPersonLine(
                                participant: job.acceptedProvider,
                                subtitle: 'Doing this job',
                                avatarSize: 38,
                              ),
                            ],
                            _ChatRow(job: job),
                          ],
                        ),
                      ),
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
        return 'The provider says the work is finished. Pay them directly — the job closes once '
            'they confirm they have received it.';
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
          job.status == 'CLOSED' ? Icons.verified_outlined : Icons.info_outline_rounded,
          size: 16,
          color: context.colors.textMuted,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
      ],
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
