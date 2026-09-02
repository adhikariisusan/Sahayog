import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_detail_section.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

/// The final step of the guided request flow: a plain-language summary
/// before the request is actually posted.
class ReviewRequestScreen extends ConsumerStatefulWidget {
  const ReviewRequestScreen({
    super.key,
    required this.category,
    required this.title,
    required this.description,
    required this.offeredAmount,
    this.latitude,
    this.longitude,
    this.address,
  });

  final Category category;
  final String title;
  final String description;
  final String offeredAmount;
  final double? latitude;
  final double? longitude;
  final String? address;

  @override
  ConsumerState<ReviewRequestScreen> createState() => _ReviewRequestScreenState();
}

class _ReviewRequestScreenState extends ConsumerState<ReviewRequestScreen> {
  bool _isSubmitting = false;
  String? _errorMessage;

  Future<void> _post() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final jobRepository = ref.read(jobRepositoryProvider);
      final job = await jobRepository.createJob(
        title: widget.title,
        description: widget.description.isEmpty ? widget.title : widget.description,
        categoryId: widget.category.id,
        offeredAmount: widget.offeredAmount,
        latitude: widget.latitude,
        longitude: widget.longitude,
        address: widget.address,
      );
      // Immediately publish — a request the client just reviewed and
      // confirmed should be visible to providers right away, not sit as an
      // invisible draft until some later, separate "publish" action.
      await jobRepository.publishJob(job.id);
      ref.invalidate(jobsProvider);
      ref.invalidate(myJobsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request posted!')));
        // NOT `route.isFirst` — this app has no named routes elsewhere, so
        // "first route in the whole Navigator history" is always the
        // pre-login OnboardingScreen (pushed by SplashScreen before login
        // ever happens), not the authenticated home. That popped straight
        // through AuthGate/ClientShell back to the marketing screen, which
        // looked exactly like being logged out even though the token was
        // still valid. Pop back to the named AuthGate route instead.
        Navigator.of(context).popUntil(ModalRoute.withName(AuthGate.routeName));
      }
    } catch (error) {
      setState(() => _errorMessage = 'Unable to post your request. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesProvider);
    final parentName = categoriesAsync.maybeWhen(
      data: (categories) {
        if (widget.category.parentCategoryId == null) return null;
        for (final c in categories) {
          if (c.id == widget.category.parentCategoryId) return c.name;
        }
        return null;
      },
      orElse: () => null,
    );

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SahayogCircleButton(
                        icon: Icons.arrow_back_rounded,
                        onPressed: () => Navigator.of(context).maybePop(),
                        semanticLabel: 'Back',
                      ),
                      const Spacer(),
                      Text('Step $requestFlowStepCount of $requestFlowStepCount',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const SahayogStepProgress(
                    stepCount: requestFlowStepCount,
                    currentStep: requestFlowStepCount - 1,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Review your request', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Check the details before posting it to providers.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: AppSpacing.page.copyWith(bottom: AppSpacing.xl),
                children: [
                  AppSurface(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceTint,
                                borderRadius: AppRadius.mdAll,
                              ),
                              child: Icon(
                                iconForCategorySlug(widget.category.slug),
                                color: AppColors.accentBlue,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (parentName != null)
                                    Text(parentName, style: theme.textTheme.bodySmall),
                                  Text(widget.category.name, style: theme.textTheme.titleMedium),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (widget.description.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xl),
                          SahayogDetailSection(
                            label: 'Details',
                            child: Text(widget.description, style: theme.textTheme.bodyLarge),
                          ),
                        ],
                        if (widget.latitude != null) ...[
                          const SizedBox(height: AppSpacing.xl),
                          SahayogDetailSection(
                            label: 'Location',
                            child: Text(
                              widget.address?.isNotEmpty ?? false
                                  ? widget.address!
                                  : '${widget.latitude!.toStringAsFixed(4)}, ${widget.longitude!.toStringAsFixed(4)}',
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SahayogPriceBlock(label: 'Your offer', amount: widget.offeredAmount),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.08),
                        borderRadius: AppRadius.mdAll,
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: AppColors.error, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.xl),
              child: SahayogPrimaryButton(
                label: 'Post Request',
                isLoading: _isSubmitting,
                onPressed: _post,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
