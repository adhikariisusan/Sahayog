import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/push_notification_service.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/domain/repositories/auth_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/forgot_password_screen.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/auth/widgets/auth_tabs.dart';
import 'package:sahayog_mobile/presentation/auth/widgets/google_phone_number_sheet.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/common/social_login_buttons.dart';
import 'package:sahayog_mobile/presentation/onboarding/role_selection_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';

/// [role] is "CLIENT" or "PROVIDER", established by [RoleSelectionScreen]
/// before this screen is ever shown — there is no in-form role picker.
/// Login doesn't need it (the account's role is already fixed server-side)
/// but register sends it, and both use it for the "Find Help" /
/// "Offer Services" wording.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, required this.role});

  final String role;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isRegistering = false;
  bool _isSubmitting = false;
  bool _acceptedTerms = false;
  String? _errorMessage;

  bool get _isProvider => widget.role == 'PROVIDER';
  String get _roleLabel => _isProvider ? 'Offer Services' : 'Find Help';

  @override
  void dispose() {
    _emailController.dispose();
    _fullNameController.dispose();
    _phoneNumberController.dispose();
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
          phoneNumber: _phoneNumberController.text.trim(),
          password: _passwordController.text,
          role: widget.role,
        );
      } else {
        await authRepository.login(email: _emailController.text.trim(), password: _passwordController.text);
      }
      // Most of these are plain (non-autoDispose) providers, so without
      // this they keep serving whichever account last populated them — a
      // Provider signing in right after a Client would see the Client's
      // cached profile and role, and their notifications and red dots.
      // One shared list, called here and on logout, because a provider
      // missing from a second copy of it is exactly how account data leaks.
      _completeAuthSuccess(isNewProviderAccount: _isRegistering && _isProvider);
    } catch (error) {
      setState(() => _errorMessage = _humanize(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final authRepository = ref.read(authRepositoryProvider);
    try {
      final outcome = await authRepository.signInWithGoogle();
      switch (outcome) {
        case GoogleSignInCancelled():
          return;
        case GoogleSignInSuccess():
          _completeAuthSuccess(isNewProviderAccount: false);
        case GoogleSignInNeedsRegistration(:final signupToken, :final fullName):
          if (!mounted) return;
          final phoneNumber = await showGooglePhoneNumberSheet(context, fullName: fullName);
          if (phoneNumber == null) return;
          await authRepository.completeGoogleRegistration(
            signupToken: signupToken,
            phoneNumber: phoneNumber,
            role: widget.role,
          );
          _completeAuthSuccess(isNewProviderAccount: _isProvider);
      }
    } catch (error) {
      setState(() => _errorMessage = _humanize(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Shared by password login/register and Google sign-in: reset every
  /// account-scoped provider (same reasoning as the comment this replaced —
  /// otherwise a new sign-in keeps serving whichever account last populated
  /// them), then hand off to AuthGate, since AuthScreen is a standalone
  /// route pushed on top of RoleSelectionScreen rather than nested inside
  /// AuthGate's reactive tree.
  void _completeAuthSuccess({required bool isNewProviderAccount}) {
    resetSessionScopedProviders(ref.container);
    // Best-effort, fire-and-forget: registering this device for push
    // shouldn't delay landing on the home screen, and a failure here must
    // never block a successful sign-in.
    ref.read(pushNotificationServiceProvider).registerCurrentToken(ref);
    if (!mounted) return;
    if (isNewProviderAccount) {
      // A new provider chooses their services as part of signing up, so
      // their first feed already leads with their trade. Skippable, and
      // skipping hides nothing — see ProviderServicesScreen.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ProviderServicesScreen(
            isOnboarding: true,
            onDone: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => const AuthGate(),
                settings: const RouteSettings(name: AuthGate.routeName),
              ),
            ),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AuthGate(), settings: const RouteSettings(name: AuthGate.routeName)),
    );
  }

  /// Turns whatever was thrown into something worth showing a person.
  ///
  /// Only an [AppFailure] carries a message written for a human — the data
  /// layer guarantees that, including for transport errors, which is why a
  /// raw `SocketException: Failed host lookup...` can no longer reach this
  /// screen. Anything else is a bug in our code, not a condition the user can
  /// act on, so it gets a generic line rather than its `toString()`.
  String _humanize(Object error) {
    if (error is AppFailure) return error.message;
    return 'Something went wrong. Please try again.';
  }

  /// Sends the user back to [RoleSelectionScreen] to pick CLIENT vs
  /// PROVIDER again. Usually just pops back to it (this screen is normally
  /// pushed on top of it), but falls back to a fresh push when there's
  /// nothing to pop to — e.g. reached via [AuthGate]'s own logged-out
  /// fallback build rather than a navigation push.
  void _changeAccountType() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RoleSelectionScreen()));
    }
  }

  /// What the role pill's subtitle line says — the one bit of copy on this
  /// screen that actually changes with state, so it earns being computed
  /// rather than hardcoded like the rest of the hero text.
  String get _modeSubtitle {
    if (_isRegistering) {
      return _isProvider
          ? 'Sign up to start finding work near you.'
          : 'Sign up to get help with everyday tasks.';
    }
    return _isProvider
        ? 'Log in to manage your jobs, bids and profile.'
        : 'Log in to manage your requests and profile.';
  }

  @override
  Widget build(BuildContext context) {
    // This screen keeps its dark-green brand look regardless of the app's
    // light/dark setting — a fixed entry-point identity, same idea as a
    // splash screen. Forcing the theme (rather than hand-picking colours)
    // keeps every descendant reading through the normal `context.colors`
    // token path; nothing below has to know it's pinned.
    return Theme(
      data: AppTheme.dark,
      child: Builder(
        builder: (context) => SahayogScaffold(
          gradient: true,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: AppSpacing.page.add(const EdgeInsets.symmetric(vertical: AppSpacing.lg)),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _isSubmitting ? null : _changeAccountType,
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Change Account Type'),
                        style: TextButton.styleFrom(
                          foregroundColor: context.colors.textMuted,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _AuthHero(isProvider: _isProvider),
                    const SizedBox(height: AppSpacing.xl),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.only(left: 6, right: AppSpacing.md, top: 6, bottom: 6),
                        decoration: BoxDecoration(
                          color: context.colors.primarySoft,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: context.colors.primary.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: context.colors.surface,
                              child: Icon(
                                _isProvider ? Icons.engineering_rounded : Icons.person_rounded,
                                size: 13,
                                color: context.colors.primary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              _roleLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: context.colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(_modeSubtitle, style: TextStyle(fontSize: 12.5, color: context.colors.textSecondary)),
                    const SizedBox(height: AppSpacing.xl),
                    AuthTabs(isRegistering: _isRegistering, onChanged: _setRegistering),
                    const SizedBox(height: 24),
                if (_isRegistering) ...[
                  SahayogTextField(
                    labelText: 'Full name',
                  textInputAction: TextInputAction.next,
                    controller: _fullNameController,
                    icon: Icons.person_outline,
                    validator: (value) => (value == null || value.isEmpty) ? 'Full name is required' : null,
                  ),
                  const SizedBox(height: 14),
                  SahayogTextField(
                    labelText: 'Phone number',
                  textInputAction: TextInputAction.next,
                    controller: _phoneNumberController,
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    validator: (value) =>
                        (value == null || value.isEmpty) ? 'Phone number is required' : null,
                  ),
                  const SizedBox(height: 14),
                ],
                SahayogTextField(
                  labelText: 'Email',
                  textInputAction: TextInputAction.next,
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
                if (!_isRegistering)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ForgotPasswordScreen(
                                    initialEmail: _emailController.text.trim(),
                                  ),
                                ),
                              ),
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                      child: const Text('Forgot password?', style: TextStyle(fontSize: 12.5)),
                    ),
                  ),
                if (_isRegistering) ...[
                  const SizedBox(height: 14),
                  SahayogTextField(
                    labelText: 'Confirm password',
                    controller: _confirmPasswordController,
                    icon: Icons.lock_outline,
                    obscureText: true,
                    validator: (value) => value != _passwordController.text ? 'Passwords do not match' : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Checkbox(
                        value: _acceptedTerms,
                        onChanged: (value) => setState(() => _acceptedTerms = value ?? false),
                      ),
                      // Plain text, not a tappable link: neither document
                      // exists yet (see Play Store submission prep in the
                      // progress tracker), and a tap that only opens a
                      // "not available yet" dialog is worse than naming the
                      // terms without pretending they're reachable. The
                      // consent checkbox itself still gates registration —
                      // only the fake navigation was removed.
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: TextStyle(fontSize: 13, color: context.colors.textMuted),
                            children: [
                              const TextSpan(text: 'I agree to the '),
                              TextSpan(
                                text: 'Terms & Conditions',
                                style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w600),
                              ),
                              const TextSpan(text: ' and '),
                              TextSpan(
                                text: 'Privacy Policy',
                                style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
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
                            style: TextStyle(color: context.colors.error, fontSize: 13, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                    Expanded(child: Divider(color: context.colors.border)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'or continue with',
                        style: TextStyle(color: context.colors.textMuted, fontSize: 12.5),
                      ),
                    ),
                    Expanded(child: Divider(color: context.colors.border)),
                  ],
                ),
                const SizedBox(height: 20),
                SocialLoginButtons(onGoogleTap: _isSubmitting ? null : _signInWithGoogle),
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
        ),
      ),
    );
  }
}

/// Logo mark + wordmark on the left, the reference illustration on the
/// right — hidden below a width where it would otherwise crowd the text,
/// so the hero still reads cleanly on a small phone.
class _AuthHero extends StatelessWidget {
  const _AuthHero({required this.isProvider});

  final bool isProvider;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showIllustration = constraints.maxWidth > 320;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SahayogLogo(size: 48, showWordmark: false),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Sahayog',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.textPrimary, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Your Services, Our Priority',
                    style: TextStyle(fontSize: 12.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
            if (showIllustration) ...[
              const SizedBox(width: AppSpacing.md),
              ClipRRect(
                borderRadius: AppRadius.lgAll,
                child: Image.asset(
                  'assets/illustrations/auth_hero.png',
                  height: 128,
                  fit: BoxFit.cover,
                  alignment: Alignment.topRight,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
