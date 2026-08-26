import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/common/job_progress_indicator.dart';

class RequestDetailsScreen extends ConsumerWidget {
  const RequestDetailsScreen({super.key, required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bidsAsync = ref.watch(jobBidsProvider(job.id));
    final attachmentsAsync = ref.watch(jobAttachmentsProvider(job.id));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(job.title)),
      body: SafeArea(
        child: ListView(
          padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 24),
          children: [
            Row(
              children: [
                Expanded(child: Text(job.title, style: Theme.of(context).textTheme.titleLarge)),
                SahayogStatusChip(status: job.status),
              ],
            ),
            const SizedBox(height: 12),
            if (job.description.isNotEmpty) ...[
              Text(job.description, style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 16),
            ],
            const Text('Offered price', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Rs. ${job.offeredAmount}',
              style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700, fontSize: 18),
            ),
            if (const {
              'ACCEPTED',
              'IN_PROGRESS',
              'COMPLETED',
            }.contains(job.status)) ...[
              const SizedBox(height: 20),
              JobProgressIndicator(status: job.status),
              const SizedBox(height: 8),
              Consumer(
                builder: (context, ref, _) {
                  final conversationAsync = ref.watch(jobConversationProvider(job.id));
                  return conversationAsync.maybeWhen(
                    data: (conversation) => conversation == null
                        ? const SizedBox.shrink()
                        : Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ChatScreen(conversation: conversation, jobTitle: job.title),
                                ),
                              ),
                              icon: const Icon(Icons.chat_bubble_outline, size: 18),
                              label: const Text('Chat'),
                            ),
                          ),
                    orElse: () => const SizedBox.shrink(),
                  );
                },
              ),
            ],
            if (job.latitude != null && job.longitude != null) ...[
              const SizedBox(height: 20),
              const Text('Location', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SahayogMapCard(
                latitude: job.latitude!,
                longitude: job.longitude!,
                caption: job.address,
              ),
            ],
            const SizedBox(height: 20),
            attachmentsAsync.maybeWhen(
              data: (attachments) => attachments.isEmpty
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Photos', style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text(
                          '${attachments.length} photo${attachments.length == 1 ? '' : 's'} attached',
                          style: const TextStyle(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
              orElse: () => const SizedBox.shrink(),
            ),
            const Text('Offers', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            bidsAsync.when(
              data: (bids) => bids.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No offers yet.', style: TextStyle(color: AppColors.textMuted)),
                    )
                  : Column(
                      children: [
                        for (final bid in bids) ...[
                          _OfferTile(job: job, bid: bid),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
              loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: SahayogLoadingState()),
              error: (error, stackTrace) => const Text(
                'Unable to load offers.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          ],
        ),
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

  Future<void> _respond(Future<Bid> Function() action) async {
    setState(() => _isSubmitting = true);
    try {
      await action();
      ref.invalidate(jobBidsProvider(widget.job.id));
      ref.invalidate(myJobsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to update this offer. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bid = widget.bid;
    final canRespond = bid.status == 'PENDING';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Rs. ${bid.amount}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.accentBlue),
                ),
                SahayogStatusChip(status: bid.status),
              ],
            ),
            if (canRespond) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SahayogPrimaryButton(
                      label: 'Accept',
                      isLoading: _isSubmitting,
                      onPressed: () => _respond(
                        () => ref.read(bidRepositoryProvider).acceptBid(jobId: widget.job.id, bidId: bid.id),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => _respond(
                              () => ref.read(bidRepositoryProvider).rejectBid(jobId: widget.job.id, bidId: bid.id),
                            ),
                      child: const Text('Reject'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
