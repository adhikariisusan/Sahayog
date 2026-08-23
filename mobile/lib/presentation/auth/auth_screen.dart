import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/widgets/auth_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/common/social_login_buttons.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isRegistering = false;
  bool _isSubmitting = false;
  bool _acceptedTerms = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _fullNameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _setRegistering(bool value) {
    if (_isRegistering == value) return;
    setState(() {
      _isRegistering = value;
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isRegistering && !_acceptedTerms) {
      setState(() => _errorMessage = 'Please accept the Terms & Conditions to continue.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final authRepository = ref.read(authRepositoryProvider);
    try {
      if (_isRegistering) {
        await authRepository.register(
          email: _emailController.text.trim(),
          fullName: _fullNameController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await authRepository.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
      ref.invalidate(isLoggedInProvider);
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showComingSoon(String title) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: const Text('This page isn\'t available yet.'),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppTheme.screenPadding.add(const EdgeInsets.symmetric(vertical: 16)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                const Center(child: SahayogLogo(size: 68)),
                const SizedBox(height: 24),
                AuthTabs(isRegistering: _isRegistering, onChanged: _setRegistering),
                const SizedBox(height: 24),
                if (_isRegistering) ...[
                  SahayogTextField(
                    labelText: 'Full name',
                    controller: _fullNameController,
                    icon: Icons.person_outline,
                    validator: (value) => (value == null || value.isEmpty) ? 'Full name is required' : null,
                  ),
                  const SizedBox(height: 14),
                ],
                SahayogTextField(
                  labelText: 'Email',
                  controller: _emailController,
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) => (value == null || value.isEmpty) ? 'Email is required' : null,
                ),
                const SizedBox(height: 14),
                SahayogTextField(
                  labelText: 'Password',
                  controller: _passwordController,
                  icon: Icons.lock_outline,
                  obscureText: true,
                  validator: (value) =>
                      (value == null || value.length < 8) ? 'Password must be at least 8 characters' : null,
                ),
                if (_isRegistering) ...[
                  const SizedBox(height: 14),
                  SahayogTextField(
                    labelText: 'Confirm password',
                    controller: _confirmPasswordController,
                    icon: Icons.lock_outline,
                    obscureText: true,
                    validator: (value) =>
                        value != _passwordController.text ? 'Passwords do not match' : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Checkbox(
                        value: _acceptedTerms,
                        onChanged: (value) => setState(() => _acceptedTerms = value ?? false),
                      ),
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('I agree to the ', style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                            GestureDetector(
                              onTap: () => _showComingSoon('Terms & Conditions'),
                              child: const Text(
                                'Terms & Conditions',
                                style: TextStyle(fontSize: 13, color: AppColors.accentBlue, fontWeight: FontWeight.w600),
                              ),
                            ),
                            const Text(' and ', style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                            GestureDetector(
                              onTap: () => _showComingSoon('Privacy Policy'),
                              child: const Text(
                                'Privacy Policy',
                                style: TextStyle(fontSize: 13, color: AppColors.accentBlue, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 22),
                SahayogPrimaryButton(
                  label: _isRegistering ? 'Create account' : 'Log in',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Divider(color: AppColors.border)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('or continue with', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                    ),
                    const Expanded(child: Divider(color: AppColors.border)),
                  ],
                ),
                const SizedBox(height: 20),
                const SocialLoginButtons(),
                const SizedBox(height: 20),
                Center(
                  child: TextButton(
                    onPressed: _isSubmitting ? null : () => _setRegistering(!_isRegistering),
                    child: Text(
                      _isRegistering ? 'Already have an account? Log in' : "Don't have an account? Register",
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
