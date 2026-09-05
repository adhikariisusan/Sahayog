import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/job_progress_indicator.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_detail_section.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';

const _liveStatuses = {'ACCEPTED', 'IN_PROGRESS', 'COMPLETED'};

/// The Client's view of one of their own requests: status, what they asked
/// for, and the offers that have come in.
class RequestDetailsScreen extends ConsumerWidget {
  const RequestDetailsScreen({super.key, required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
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
              child: ListView(
                padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.mdAll),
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
                  SahayogPriceBlock(label: 'You offered', amount: job.offeredAmount),
                  if (_liveStatuses.contains(job.status)) ...[
                    const SizedBox(height: AppSpacing.xl),
                    AppSurface(
                      child: Column(
                        children: [
                          JobProgressIndicator(status: job.status),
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
                      label: 'Location',
                      child: SahayogMapCard(
                        latitude: job.latitude!,
                        longitude: job.longitude!,
                        caption: job.address,
                      ),
                    ),
                  ],
                  attachmentsAsync.maybeWhen(
                    data: (attachments) => attachments.isEmpty
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xl),
                            child: SahayogDetailSection(
                              label: 'Photos',
                              child: Text(
                                '${attachments.length} photo${attachments.length == 1 ? '' : 's'} attached',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  bidsAsync.when(
                    data: (bids) => SahayogDetailSection(
                      label: bids.isEmpty ? 'Offers' : 'Offers (${bids.length})',
                      child: bids.isEmpty
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppSpacing.xl),
                              decoration: BoxDecoration(
                                color: context.colors.primarySoft,
                                borderRadius: AppRadius.lgAll,
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.hourglass_empty_rounded,
                                    color: context.colors.textMuted,
                                    size: 24,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text('Waiting for offers', style: theme.textTheme.titleSmall),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Providers nearby will respond soon.',
                                    style: theme.textTheme.bodySmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: [
                                for (final bid in bids) ...[
                                  _OfferTile(job: job, bid: bid),
                                  const SizedBox(height: AppSpacing.md),
                                ],
                              ],
                            ),
                    ),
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
                    label: 'Message provider',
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

class _OfferTile extends ConsumerStatefulWidget {
  const _OfferTile({required this.job, required this.bid});

  final Job job;
  final Bid bid;

  @override
  ConsumerState<_OfferTile> createState() => _OfferTileState();
}

class _OfferTileState extends ConsumerState<_OfferTile> {
  bool _isSubmitting = false;

  Future<void> _respond(Future<Bid> Function() action) async {
    setState(() => _isSubmitting = true);
    try {
      await action();
      ref.invalidate(jobBidsProvider(widget.job.id));
      ref.invalidate(myJobsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to update this offer. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bid = widget.bid;
    final canRespond = bid.status == 'PENDING';

    return AppSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: context.colors.primarySoft,
                child: Icon(Icons.person_outline_rounded, color: context.colors.primary, size: 19),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Offer received', style: Theme.of(context).textTheme.bodySmall),
                    Text(
                      'Rs. ${bid.amount}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: context.colors.primary),
                    ),
                  ],
                ),
              ),
              SahayogStatusChip(status: bid.status),
            ],
          ),
          if (canRespond) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, color: context.colors.borderSoft),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: SahayogPrimaryButton(
                    label: 'Accept',
                    compact: true,
                    isLoading: _isSubmitting,
                    onPressed: () => _respond(
                      () => ref.read(bidRepositoryProvider).acceptBid(jobId: widget.job.id, bidId: bid.id),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: SahayogSecondaryButton(
                    label: 'Reject',
                    compact: true,
                    onPressed: _isSubmitting
                        ? null
                        : () => _respond(
                            () => ref
                                .read(bidRepositoryProvider)
                                .rejectBid(jobId: widget.job.id, bidId: bid.id),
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
