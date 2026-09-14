import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/admin/admin_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_detail_section.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// An admin settling one DISPUTED job: choose Close (this is legitimately
/// done) or Reopen (not resolved yet), write a required note, submit.
///
/// Pops `true` once resolved, so the caller (`AdminDisputesScreen`) knows
/// to drop this job from its list.
class AdminDisputeResolveScreen extends ConsumerStatefulWidget {
  const AdminDisputeResolveScreen({super.key, required this.job});

  final DisputedJob job;

  @override
  ConsumerState<AdminDisputeResolveScreen> createState() => _AdminDisputeResolveScreenState();
}

class _AdminDisputeResolveScreenState extends ConsumerState<AdminDisputeResolveScreen> {
  static const _outcomes = ['CLOSE', 'REOPEN'];
  static const _labels = ['Close — paid', 'Reopen — not resolved'];

  int _selected = 0;
  final _noteController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final note = _noteController.text.trim();
    if (note.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('A note is required to resolve a dispute.')));
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(adminRepositoryProvider).resolveDispute(
            widget.job.id,
            outcome: _outcomes[_selected],
            note: note,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to resolve this dispute. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Resolve Dispute'),
            Expanded(
              child: ListView(
                padding: AppSpacing.page.copyWith(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.navBarClearance(context),
                ),
                children: [
                  AppSurface(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(job.title, style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        Text(job.description, style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SahayogPriceBlock(label: 'Job amount', amount: job.effectiveAmount),
                  const SizedBox(height: AppSpacing.lg),
                  if (job.client != null || job.acceptedProvider != null)
                    SahayogDetailSection(
                      label: 'Parties',
                      child: Column(
                        children: [
                          if (job.client != null)
                            SahayogPersonLine(participant: job.client!, subtitle: 'Client'),
                          if (job.acceptedProvider != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            SahayogPersonLine(participant: job.acceptedProvider!, subtitle: 'Provider'),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xl),
                  SahayogDetailSection(
                    label: 'Outcome',
                    child: SahayogSegmentedTabs(
                      labels: _labels,
                      selectedIndex: _selected,
                      onSelected: (index) => setState(() => _selected = index),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SahayogTextField(
                    labelText: 'Note',
                    hintText: 'What did you find, and why this outcome?',
                    controller: _noteController,
                    maxLines: 4,
                    helperText: 'Shown to both the client and the provider.',
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SahayogPrimaryButton(
                    label: 'Submit resolution',
                    isLoading: _submitting,
                    onPressed: _submit,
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
