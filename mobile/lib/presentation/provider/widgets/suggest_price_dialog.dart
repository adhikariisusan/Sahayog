import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// What a provider is proposing, and why.
class SuggestedPrice {
  const SuggestedPrice({required this.amount, this.note});

  final String amount;

  /// The reason for the price. Persisted with the offer by the backend, so
  /// the client sees it in their notification, in the offer itself, and
  /// still later when they look back at the negotiation.
  final String? note;
}

/// Shows the "Suggest a different price" sheet and returns what the provider
/// proposed, or null if they cancelled.
///
/// A bottom sheet rather than a dialog: it keeps the job visible behind it
/// and puts the fields within thumb reach. Deliberately not called "Counter
/// Bid" anywhere in the worker-facing copy — this is one number and a
/// sentence, not an auction.
Future<SuggestedPrice?> showSuggestPriceDialog(BuildContext context, Job job) {
  final amountController = TextEditingController();
  final noteController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  return showModalBottomSheet<SuggestedPrice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    builder: (context) => Padding(
      // Lifts the sheet above the keyboard rather than letting it cover the
      // field the user is typing into.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.colors.border,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('Suggest a different price', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.xs),
                // Says plainly what pressing the button does, so nobody
                // expects the job to be theirs afterwards.
                Text(
                  'The client will see your price and your reason, and can accept or decline it. '
                  'The job is not yours until they accept.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(color: context.colors.primarySoft, borderRadius: AppRadius.mdAll),
                  child: Row(
                    children: [
                      Text(
                        'Client is offering',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const Spacer(),
                      Text('Rs. ${job.offeredAmount}', style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SahayogTextField(
                  labelText: 'Your price (Rs.)',
                  hintText: 'The total you want to be paid',
                  controller: amountController,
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
                  labelText: 'Why this price?',
                  hintText: 'e.g. Extra plumbing work is required based on the description.',
                  controller: noteController,
                  icon: Icons.notes_outlined,
                  maxLines: 3,
                  validator: (value) =>
                      (value != null && value.trim().length > 500)
                          ? 'Keep this under 500 characters'
                          : null,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'A short reason makes clients far more likely to accept.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xl),
                SahayogPrimaryButton(
                  label: 'Send to client',
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    final note = noteController.text.trim();
                    Navigator.of(context).pop(
                      SuggestedPrice(
                        amount: amountController.text.trim(),
                        note: note.isEmpty ? null : note,
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
