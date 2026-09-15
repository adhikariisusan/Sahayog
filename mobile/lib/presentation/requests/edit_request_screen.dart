import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_source_sheet.dart';

/// The client editing a request that's still open for negotiation — only
/// reachable pre-accept (see [Job.isSettled]), matching the backend's own
/// `assert_editable`. Deliberately a plain form rather than reusing
/// [CreateRequestScreen]'s guided Q&A flow: that flow composes `description`
/// from a category-specific question spec, which has no reverse mapping
/// back from an existing, already-posted job's freeform text.
class EditRequestScreen extends ConsumerStatefulWidget {
  const EditRequestScreen({super.key, required this.job});

  final Job job;

  @override
  ConsumerState<EditRequestScreen> createState() => _EditRequestScreenState();
}

class _EditRequestScreenState extends ConsumerState<EditRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descriptionController;
  late final TextEditingController _amountController;

  double? _latitude;
  double? _longitude;
  String? _address;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController(text: widget.job.description);
    _amountController = TextEditingController(text: widget.job.offeredAmount);
    _latitude = widget.job.latitude;
    _longitude = widget.job.longitude;
    _address = widget.job.address;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _setLocation() async {
    final picked = await showLocationSourceSheet(
      context,
      initialLatitude: _latitude,
      initialLongitude: _longitude,
      initialAddress: _address,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _latitude = picked.latitude;
      _longitude = picked.longitude;
      _address = picked.address;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await ref.read(jobRepositoryProvider).editJob(
            jobId: widget.job.id,
            description: _descriptionController.text.trim(),
            offeredAmount: _amountController.text.trim(),
            latitude: _latitude,
            longitude: _longitude,
            address: _address,
          );
      ref.invalidate(myJobsProvider);
      ref.invalidate(jobDetailProvider(widget.job.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request updated.')));
        Navigator.of(context).pop();
      }
    } catch (error) {
      final message = error is AppFailure ? error.message : 'Unable to save your changes. Please try again.';
      setState(() => _errorMessage = message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Edit request'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                  children: [
                    Text(
                      'Anyone who has already offered on this will be told it changed.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SahayogTextField(
                      labelText: 'What you need',
                      controller: _descriptionController,
                      maxLines: 4,
                      validator: (value) =>
                          (value == null || value.trim().isEmpty) ? 'Describe what you need' : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SahayogTextField(
                      labelText: 'How much will you pay for this job?',
                      hintText: 'Total for the whole job, in Rs.',
                      controller: _amountController,
                      icon: Icons.payments_outlined,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        final parsed = value == null ? null : double.tryParse(value);
                        if (parsed == null || parsed <= 0) return 'Enter a valid amount greater than 0';
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppSurface(
                      onTap: _setLocation,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: _address == null
                                  ? context.colors.primarySoft
                                  : context.colors.primary.withValues(alpha: 0.1),
                              borderRadius: AppRadius.mdAll,
                            ),
                            child: Icon(
                              _address == null ? Icons.add_location_alt_outlined : Icons.place_rounded,
                              color: context.colors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _address == null ? 'Set location' : 'Location',
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _address ?? 'Helps nearby providers find your job',
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: context.colors.textMuted),
                        ],
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: context.colors.error.withValues(alpha: 0.08),
                          borderRadius: AppRadius.mdAll,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: context.colors.error, size: 18),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: TextStyle(color: context.colors.error, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.xl),
              child: SahayogPrimaryButton(
                label: 'Save changes',
                isLoading: _isSaving,
                onPressed: _isSaving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
