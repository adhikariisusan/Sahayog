import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/security_question.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

/// Sets up (or changes) the two security-question answers this account can
/// recover a forgotten password with — entirely optional, and the only
/// recovery path that needs no email server configured. Reachable only
/// from Profile, since there's nothing to show a signed-out person here.
class SecurityQuestionsScreen extends ConsumerStatefulWidget {
  const SecurityQuestionsScreen({super.key});

  @override
  ConsumerState<SecurityQuestionsScreen> createState() => _SecurityQuestionsScreenState();
}

class _SecurityQuestionsScreenState extends ConsumerState<SecurityQuestionsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstAnswerController = TextEditingController();
  final _secondAnswerController = TextEditingController();
  String? _firstQuestionId;
  String? _secondQuestionId;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _firstAnswerController.dispose();
    _secondAnswerController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_firstQuestionId == _secondQuestionId) {
      setState(() => _errorMessage = 'Choose two different questions.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(userRepositoryProvider).setSecurityAnswers([
        (questionId: _firstQuestionId!, answer: _firstAnswerController.text),
        (questionId: _secondQuestionId!, answer: _secondAnswerController.text),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Account recovery is set up.')));
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to save. Please try again.';
        setState(() => _errorMessage = message);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(
              title: 'Account recovery',
              subtitle: 'Answer two questions in case you forget your password',
            ),
            Expanded(
              child: FutureBuilder<List<SecurityQuestion>>(
                future: ref.read(userRepositoryProvider).fetchSecurityQuestionCatalog(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const SahayogLoadingState();
                  }
                  if (snapshot.hasError) {
                    return SahayogErrorState.forError(
                      snapshot.error,
                      fallback: 'Unable to load security questions.',
                      onRetry: () => setState(() {}),
                    );
                  }
                  return _buildForm(context, snapshot.data!);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, List<SecurityQuestion> questions) {
    return SingleChildScrollView(
      padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xxl),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _questionDropdown(
              questions: questions,
              value: _firstQuestionId,
              onChanged: (value) => setState(() => _firstQuestionId = value),
            ),
            const SizedBox(height: 14),
            SahayogTextField(
              labelText: 'Your answer',
              controller: _firstAnswerController,
              icon: Icons.question_answer_outlined,
              validator: (value) => (value == null || value.trim().isEmpty) ? 'Answer is required' : null,
            ),
            const SizedBox(height: AppSpacing.xl),
            _questionDropdown(
              questions: questions,
              value: _secondQuestionId,
              onChanged: (value) => setState(() => _secondQuestionId = value),
            ),
            const SizedBox(height: 14),
            SahayogTextField(
              labelText: 'Your answer',
              controller: _secondAnswerController,
              icon: Icons.question_answer_outlined,
              validator: (value) => (value == null || value.trim().isEmpty) ? 'Answer is required' : null,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(_errorMessage!, style: TextStyle(color: context.colors.error, fontSize: 13)),
            ],
            const SizedBox(height: AppSpacing.xl),
            SahayogPrimaryButton(label: 'Save', isLoading: _isSubmitting, onPressed: _save),
          ],
        ),
      ),
    );
  }

  Widget _questionDropdown({
    required List<SecurityQuestion> questions,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: const InputDecoration(labelText: 'Question'),
      items: [
        for (final question in questions)
          DropdownMenuItem(value: question.id, child: Text(question.text, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: onChanged,
      validator: (value) => value == null ? 'Choose a question' : null,
    );
  }
}
