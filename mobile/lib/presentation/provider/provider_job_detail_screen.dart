import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_detail_section.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/provider/widgets/suggest_price_dialog.dart';

/// The Provider's view of one job: what the work is, what it pays, where it
/// is, and the two decisions available — Accept, or Suggest Price.
class ProviderJobDetailScreen extends ConsumerStatefulWidget {
  const ProviderJobDetailScreen({super.key, required this.job});

  final Job job;

  @override
  ConsumerState<ProviderJobDetailScreen> createState() => _ProviderJobDetailScreenState();
}

class _ProviderJobDetailScreenState extends ConsumerState<ProviderJobDetailScreen> {
  bool _isSubmitting = false;

  /// Re-read everything this action could have changed, whether it worked or
  /// not — a failure normally means the job moved on underneath this screen,
  /// which is precisely when the screen most needs correcting.
  void _refresh() {
    ref.invalidate(providerFeedJobsProvider);
    ref.invalidate(myEngagementsProvider);
    ref.invalidate(jobDetailProvider(widget.job.id));
  }

  Future<void> _takeJob(Job job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Take this job?'),
        content: Text(
          'You will be hired for Rs. ${job.offeredAmount} and can start straight away. '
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
      await ref.read(bidRepositoryProvider).acceptOffer(job.id);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("You're hired — find it under My Jobs.")),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This job is no longer available — someone else took it.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _suggestPrice(Job job) async {
    final suggestion = await showSuggestPriceDialog(context, job);
    if (suggestion == null) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(bidRepositoryProvider).submitBid(
            jobId: job.id,
            amount: suggestion.amount,
            note: suggestion.note,
          );
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Price sent. The client will reply — see My Jobs.')),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to send your price. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The job as the server currently has it, falling back to the snapshot
    // this screen was pushed with only while that is loading. Deciding which
    // buttons to show from a snapshot taken several navigations ago is how a
    // provider ends up offered "Take this job" on a job that is already gone.
    final job = ref
        .watch(jobDetailProvider(widget.job.id))
        .maybeWhen(data: (value) => value, orElse: () => widget.job);
    final theme = Theme.of(context);
    final attachmentsAsync = ref.watch(jobAttachmentsProvider(job.id));
    final routeAsync = ref.watch(jobRouteProvider(job.id));
    final isOpen = job.isOpenForOffers;

    Category? category;
    for (final c
        in ref.watch(categoriesProvider).maybeWhen(data: (c) => c, orElse: () => const <Category>[])) {
      if (c.id == job.categoryId) category = c;
    }

    return SahayogScaffold(
      gradient: true,
      gradientColors: context.colors.headerWash,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Job details'),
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
                  SahayogPriceBlock(
                    label: job.isSettled ? 'Agreed price' : 'Client is offering',
                    amount: job.effectiveAmount,
                  ),
                  if (job.description.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xl),
                    SahayogDetailSection(
                      label: 'What the client needs',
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
                        caption: routeAsync.when(
                          data: (route) =>
                              '${route.distanceKm.toStringAsFixed(1)} km away · Approx. ${route.estimatedTravelTimeMinutes} min',
                          loading: () => 'Calculating distance...',
                          error: (error, stackTrace) =>
                              job.address ?? 'Set your location in Profile to see distance',
                        ),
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
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.photo_library_outlined,
                                    size: 16,
                                    color: context.colors.textMuted,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    '${attachments.length} photo${attachments.length == 1 ? '' : 's'} attached',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            if (isOpen)
              Container(
                padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  border: Border(top: BorderSide(color: context.colors.borderSoft)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: SahayogPrimaryButton(
                          label: 'Take this job',
                          isLoading: _isSubmitting,
                          onPressed: _isSubmitting ? null : () => _takeJob(job),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: SahayogSecondaryButton(
                          label: 'Suggest price',
                          onPressed: _isSubmitting ? null : () => _suggestPrice(job),
                        ),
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
