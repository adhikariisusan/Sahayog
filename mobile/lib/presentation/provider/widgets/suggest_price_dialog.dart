import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// Shows the "Suggest Price" dialog for a job and returns the entered
/// amount, or null if the provider cancelled. Deliberately not called
/// "Counter Bid" anywhere in the worker-facing copy.
Future<String?> showSuggestPriceDialog(BuildContext context, Job job) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();

  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Suggest Price'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Client offered: Rs. ${job.offeredAmount}', style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 14),
            SahayogTextField(
              labelText: 'Your price',
              controller: controller,
              icon: Icons.payments_outlined,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                final parsed = value == null ? null : double.tryParse(value);
                if (parsed == null || parsed <= 0) return 'Enter a valid amount greater than 0';
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        SahayogPrimaryButton(
          label: 'Send Offer',
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(context).pop(controller.text.trim());
            }
          },
        ),
      ],
    ),
  );
}
