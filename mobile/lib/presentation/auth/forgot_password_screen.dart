import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/security_question.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// Two ways to prove it's you, each its own multi-step flow: an emailed
/// 6-digit code (needs SMTP configured on the backend — see
/// password_reset_service.py), or the two security questions the account
/// set up in Profile (works with zero external dependency — see
/// security_question_service.py). Neither is a clickable link: this app
/// has no deep-link/universal-link wiring anywhere, so anything that has
/// to be typed back works identically on iOS and Android with zero
/// platform config.
enum _Method { emailCode, securityQuestions }

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  /// Pre-fills the email step from whatever was already typed on the login
  /// form, so a person who mistypes their password doesn't have to type
  /// their email twice.
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(text: widget.initialEmail ?? '');
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _firstAnswerController = TextEditingController();
  final _secondAnswerController = TextEditingController();

  _Method? _method;
  bool _detailsSubmitted = false;
  List<SecurityQuestion> _questions = const [];
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _firstAnswerController.dispose();
    _secondAnswerController.dispose();
    super.dispose();
  }

  void _chooseMethod(_Method method) => setState(() {
        _method = method;
        _errorMessage = null;
      });

  Future<void> _requestEmailCode() async {
    if (!_emailFormKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestPasswordReset(_emailController.text.trim());
      if (!mounted) return;
      setState(() => _detailsSubmitted = true);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _humanize(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _confirmEmailCodeReset() async {
    if (!_resetFormKey.currentState!.validate()) return;
    await _run(
      () => ref.read(authRepositoryProvider).confirmPasswordReset(
            email: _emailController.text.trim(),
            code: _codeController.text.trim(),
            newPassword: _newPasswordController.text,
          ),
    );
  }

  Future<void> _findMySecurityQuestions() async {
    if (!_emailFormKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final questions =
          await ref.read(authRepositoryProvider).startSecurityQuestionReset(_emailController.text.trim());
      if (!mounted) return;
      setState(() {
        _questions = questions;
        _detailsSubmitted = true;
      });
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _humanize(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _confirmSecurityQuestionReset() async {
    if (!_resetFormKey.currentState!.validate()) return;
    await _run(
      () => ref.read(authRepositoryProvider).confirmSecurityQuestionReset(
            email: _emailController.text.trim(),
            answers: [
              (questionId: _questions[0].id, answer: _firstAnswerController.text),
              (questionId: _questions[1].id, answer: _secondAnswerController.text),
            ],
            newPassword: _newPasswordController.text,
          ),
    );
  }

  /// Shared by both confirm steps: the call either sets a new password and
  /// signs the account in, or throws — nothing else to branch on.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await action();
      // Same reasoning as AuthScreen._completeAuthSuccess: without this,
      // whoever was signed in before (if anyone) keeps having their cached
      // profile, jobs and notifications served to the account that just
      // signed in via this reset.
      resetSessionScopedProviders(ref.container);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const AuthGate(),
          settings: const RouteSettings(name: AuthGate.routeName),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _humanize(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _humanize(Object error) =>
      error is AppFailure ? error.message : 'Something went wrong. Please try again.';

  @override
  Widget build(BuildContext context) {
    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Forgot password'),
            Expanded(
              child: SingleChildScrollView(
                padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xxl),
                child: _buildBody(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final method = _method;
    if (method == null) return _buildMethodChoice(context);
    if (!_detailsSubmitted) return _buildEmailStep(context, method);
    return method == _Method.emailCode
        ? _buildEmailCodeResetStep(context)
        : _buildSecurityQuestionResetStep(context);
  }

  Widget _buildMethodChoice(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('How would you like to reset it?', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.xl),
        _MethodCard(
          icon: Icons.quiz_outlined,
          title: 'Answer my security questions',
          description: 'Works right away — no email needed.',
          onTap: () => _chooseMethod(_Method.securityQuestions),
        ),
        const SizedBox(height: AppSpacing.md),
        _MethodCard(
          icon: Icons.mail_outline,
          title: 'Email me a code',
          description: 'Sends a 6-digit code to your email.',
          onTap: () => _chooseMethod(_Method.emailCode),
        ),
      ],
    );
  }

  Widget _buildEmailStep(BuildContext context, _Method method) {
    final isSecurityQuestions = method == _Method.securityQuestions;
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isSecurityQuestions
                ? "Enter the email on your account and we'll show your security questions."
                : "Enter the email on your account and we'll send you a code to reset your password.",
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          SahayogTextField(
            labelText: 'Email',
            controller: _emailController,
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            validator: (value) => (value == null || value.isEmpty) ? 'Email is required' : null,
          ),
          _buildError(),
          const SizedBox(height: AppSpacing.xl),
          SahayogPrimaryButton(
            label: isSecurityQuestions ? 'Continue' : 'Send reset code',
            isLoading: _isSubmitting,
            onPressed: isSecurityQuestions ? _findMySecurityQuestions : _requestEmailCode,
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: TextButton(
              onPressed: _isSubmitting ? null : () => setState(() => _method = null),
              child: const Text('Choose a different way'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailCodeResetStep(BuildContext context) {
    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'If ${_emailController.text.trim()} has an account, a 6-digit code was sent to it. '
            "Enter it below with your new password.",
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          SahayogTextField(
            labelText: 'Reset code',
            controller: _codeController,
            icon: Icons.pin_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            validator: (value) =>
                (value == null || value.trim().length != 6) ? 'Enter the 6-digit code' : null,
          ),
          ..._newPasswordFields(),
          _buildError(),
          const SizedBox(height: AppSpacing.xl),
          SahayogPrimaryButton(
            label: 'Reset password',
            isLoading: _isSubmitting,
            onPressed: _confirmEmailCodeReset,
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: TextButton(
              onPressed: _isSubmitting ? null : () => setState(() => _detailsSubmitted = false),
              child: const Text("Didn't get a code? Try again"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityQuestionResetStep(BuildContext context) {
    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_questions[0].text, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          SahayogTextField(
            labelText: 'Your answer',
            controller: _firstAnswerController,
            icon: Icons.question_answer_outlined,
            textInputAction: TextInputAction.next,
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Answer is required' : null,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(_questions[1].text, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          SahayogTextField(
            labelText: 'Your answer',
            controller: _secondAnswerController,
            icon: Icons.question_answer_outlined,
            textInputAction: TextInputAction.next,
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Answer is required' : null,
          ),
          ..._newPasswordFields(),
          _buildError(),
          const SizedBox(height: AppSpacing.xl),
          SahayogPrimaryButton(
            label: 'Reset password',
            isLoading: _isSubmitting,
            onPressed: _confirmSecurityQuestionReset,
          ),
        ],
      ),
    );
  }

  List<Widget> _newPasswordFields() {
    return [
      const SizedBox(height: AppSpacing.xl),
      SahayogTextField(
        labelText: 'New password',
        controller: _newPasswordController,
        icon: Icons.lock_outline,
        obscureText: true,
        textInputAction: TextInputAction.next,
        validator: (value) =>
            (value == null || value.length < 8) ? 'Password must be at least 8 characters' : null,
      ),
      const SizedBox(height: 14),
      SahayogTextField(
        labelText: 'Confirm new password',
        controller: _confirmPasswordController,
        icon: Icons.lock_outline,
        obscureText: true,
        textInputAction: TextInputAction.done,
        validator: (value) => value != _newPasswordController.text ? 'Passwords do not match' : null,
      ),
    ];
  }

  Widget _buildError() {
    if (_errorMessage == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Container(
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
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: context.colors.primarySoft, borderRadius: AppRadius.mdAll),
            child: Icon(icon, color: context.colors.primary, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(description, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.colors.textMuted),
        ],
      ),
    );
  }
}
