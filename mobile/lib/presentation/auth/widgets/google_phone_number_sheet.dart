import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// The one extra field Google sign-in can't supply, asked for right after
/// the account picker succeeds for a brand-new user — see
/// GoogleSignInNeedsRegistration. Returns the phone number, or null if the
/// user backed out (no account is created until this is answered).
Future<String?> showGooglePhoneNumberSheet(BuildContext context, {required String fullName}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    builder: (context) => _GooglePhoneNumberSheet(fullName: fullName),
  );
}

class _GooglePhoneNumberSheet extends StatefulWidget {
  const _GooglePhoneNumberSheet({required this.fullName});

  final String fullName;

  @override
  State<_GooglePhoneNumberSheet> createState() => _GooglePhoneNumberSheetState();
}

class _GooglePhoneNumberSheetState extends State<_GooglePhoneNumberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_phoneController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
          child: Form(
            key: _formKey,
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
                Text('One last thing, ${widget.fullName}', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Add a phone number to finish setting up your account.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                SahayogTextField(
                  labelText: 'Phone number',
                  controller: _phoneController,
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  validator: (value) => (value == null || value.isEmpty) ? 'Phone number is required' : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                SahayogPrimaryButton(label: 'Continue', onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
