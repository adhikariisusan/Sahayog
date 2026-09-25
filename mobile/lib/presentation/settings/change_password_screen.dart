import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// Requires the current password — unlike the forgot-password flow, which
/// exists for someone who no longer has it.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(userRepositoryProvider).changePassword(
            currentPassword: _currentController.text,
            newPassword: _newController.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed.')));
        Navigator.of(context).pop();
      }
    } catch (error) {
      setState(() {
        _errorMessage = error is AppFailure ? error.message : 'Unable to change your password. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SahayogScaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.page.add(const EdgeInsets.symmetric(vertical: AppSpacing.lg)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SahayogAppBar(title: 'Change Password'),
                const SizedBox(height: AppSpacing.xl),
                SahayogTextField(
                  labelText: 'Current password',
                  controller: _currentController,
                  icon: Icons.lock_outline,
                  obscureText: true,
                  validator: (value) =>
                      (value == null || value.isEmpty) ? 'Enter your current password' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: 'New password',
                  controller: _newController,
                  icon: Icons.lock_outline,
                  obscureText: true,
                  validator: (value) =>
                      (value == null || value.length < 8) ? 'Password must be at least 8 characters' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: 'Confirm new password',
                  controller: _confirmController,
                  icon: Icons.lock_outline,
                  obscureText: true,
                  validator: (value) => value != _newController.text ? 'Passwords do not match' : null,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(_errorMessage!, style: TextStyle(color: context.colors.error)),
                ],
                const SizedBox(height: AppSpacing.xl),
                SahayogPrimaryButton(
                  label: 'Change password',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
