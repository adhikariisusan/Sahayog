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
  late final TextEditingController _addressController;

  double? _latitude;
  double? _longitude;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController(text: widget.job.description);
    _amountController = TextEditingController(text: widget.job.offeredAmount);
    _addressController = TextEditingController(text: widget.job.address ?? '');
    _latitude = widget.job.latitude;
    _longitude = widget.job.longitude;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    _addressController.dispose();
    super.dispose();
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
            address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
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
                    SahayogTextField(
                      labelText: 'Address or landmark (optional)',
                      controller: _addressController,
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
