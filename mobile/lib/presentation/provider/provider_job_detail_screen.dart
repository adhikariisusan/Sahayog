import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/provider/widgets/suggest_price_dialog.dart';

class ProviderJobDetailScreen extends ConsumerStatefulWidget {
  const ProviderJobDetailScreen({super.key, required this.job});

  final Job job;

  @override
  ConsumerState<ProviderJobDetailScreen> createState() => _ProviderJobDetailScreenState();
}

class _ProviderJobDetailScreenState extends ConsumerState<ProviderJobDetailScreen> {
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
        Navigator.of(context).pop();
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
        Navigator.of(context).pop();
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
    final job = widget.job;
    final categoriesAsync = ref.watch(categoriesProvider);
    final attachmentsAsync = ref.watch(jobAttachmentsProvider(job.id));
    final routeAsync = ref.watch(jobRouteProvider(job.id));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(job.title)),
      body: SafeArea(
        child: ListView(
          padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 24),
          children: [
            categoriesAsync.maybeWhen(
              data: (categories) {
                Category? match;
                for (final c in categories) {
                  if (c.id == job.categoryId) match = c;
                }
                return match == null
                    ? const SizedBox.shrink()
                    : Text(
                        match.name,
                        style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700),
                      );
              },
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(job.title, style: Theme.of(context).textTheme.titleLarge)),
                SahayogStatusChip(status: job.status),
              ],
            ),
            const SizedBox(height: 12),
            Text(job.description, style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 16),
            const Text('Client offered', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Rs. ${job.offeredAmount}',
              style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700, fontSize: 20),
            ),
            const SizedBox(height: 20),
            if (job.latitude != null && job.longitude != null) ...[
              SahayogMapCard(
                latitude: job.latitude!,
                longitude: job.longitude!,
                caption: routeAsync.when(
                  data: (route) => '${route.distanceKm} km away · Approx. ${route.estimatedTravelTimeMinutes} min',
                  loading: () => 'Calculating distance...',
                  error: (error, stackTrace) => job.address ?? 'Set your location to see distance',
                ),
              ),
              const SizedBox(height: 20),
            ],
            attachmentsAsync.maybeWhen(
              data: (attachments) => attachments.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Row(
                        children: [
                          const Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.textMuted),
                          const SizedBox(width: 6),
                          Text(
                            '${attachments.length} photo${attachments.length == 1 ? '' : 's'} attached',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
              orElse: () => const SizedBox.shrink(),
            ),
            if (job.status == 'PUBLISHED' || job.status == 'BIDS_RECEIVED') ...[
              Row(
                children: [
                  Expanded(
                    child: SahayogPrimaryButton(label: 'Accept Job', isLoading: _isSubmitting, onPressed: _accept),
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
            ],
          ],
        ),
      ),
    );
  }
}
