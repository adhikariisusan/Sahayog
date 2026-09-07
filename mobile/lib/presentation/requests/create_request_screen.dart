import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_segmented_tabs.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/requests/request_form_specs.dart';
import 'package:sahayog_mobile/presentation/requests/review_request_screen.dart';

/// Total steps in the guided request flow, including the review screen —
/// shared with [ReviewRequestScreen] so both render the same progress rail.
const int requestFlowStepCount = 4;

/// The guided request flow, split into short steps rather than one long
/// form: details → when & where → budget, then [ReviewRequestScreen].
///
/// Every answer is still composed into the plain title/description/
/// offered_amount the backend's Job model accepts (see
/// request_form_specs.dart) — the steps are a UI affordance, not a schema
/// change.
class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({super.key, required this.category, this.parentSlug});

  final Category category;
  final String? parentSlug;

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final _pageController = PageController();
  final _detailsFormKey = GlobalKey<FormState>();
  final _budgetFormKey = GlobalKey<FormState>();

  final _offeredAmountController = TextEditingController();
  final _notesController = TextEditingController();
  late final RequestFormSpec _spec;
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, String> _choiceAnswers = {};

  int _step = 0;
  double? _latitude;
  double? _longitude;
  String? _address;

  /// The "when do you need it?" question is pulled out of the details step
  /// so it can headline the scheduling step instead.
  static const _whenKey = 'when';

  List<RequestQuestion> get _detailQuestions => _spec.questions.where((q) => q.key != _whenKey).toList();

  RequestQuestion? get _whenQuestion {
    for (final q in _spec.questions) {
      if (q.key == _whenKey) return q;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _spec = formSpecForCategory(slug: widget.category.slug, parentSlug: widget.parentSlug);
    for (final question in _spec.questions) {
      if (question.choices == null) {
        _textControllers[question.key] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _offeredAmountController.dispose();
    _notesController.dispose();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _goTo(int step) {
    setState(() => _step = step);
    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      if (!_detailsFormKey.currentState!.validate()) return;
      _goTo(1);
    } else if (_step == 1) {
      _goTo(2);
    } else {
      if (!_budgetFormKey.currentState!.validate()) return;
      _review();
    }
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
    } else {
      _goTo(_step - 1);
    }
  }

  void _review() {
    final lines = <String>[];
    for (final question in _spec.questions) {
      final answer = question.choices != null
          ? _choiceAnswers[question.key]
          : _textControllers[question.key]?.text.trim();
      if (answer != null && answer.isNotEmpty) {
        lines.add('${question.label}: $answer');
      }
    }
    final notes = _notesController.text.trim();
    if (notes.isNotEmpty) lines.add('Additional notes: $notes');

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReviewRequestScreen(
          category: widget.category,
          title: widget.category.name,
          description: lines.join('\n'),
          offeredAmount: _offeredAmountController.text.trim(),
          latitude: _latitude,
          longitude: _longitude,
          address: _address,
        ),
      ),
    );
  }

  Future<void> _setLocation() async {
    final addressController = TextEditingController(text: _address ?? '');
    final latController = TextEditingController(text: _latitude?.toString() ?? '');
    final lngController = TextEditingController(text: _longitude?.toString() ?? '');
    final dialogFormKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Where is the work?'),
        content: SingleChildScrollView(
          child: Form(
            key: dialogFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Providers use this to see how far away the job is.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: 'Address or landmark (optional)',
                  controller: addressController,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: 'Latitude',
                  controller: latController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: 'Longitude',
                  controller: lngController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          SahayogPrimaryButton(
            label: 'Save',
            onPressed: () {
              if (dialogFormKey.currentState!.validate()) Navigator.of(context).pop(true);
            },
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _latitude = double.parse(latController.text);
        _longitude = double.parse(lngController.text);
        _address = addressController.text.trim().isEmpty ? null : addressController.text.trim();
      });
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
            _FlowHeader(step: _step, category: widget.category.name, onBack: _back),
            Expanded(
              child: PageView(
                controller: _pageController,
                // Steps advance via the Continue button so validation always
                // runs; swiping past an invalid step would skip it.
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _DetailsStep(
                    formKey: _detailsFormKey,
                    questions: _detailQuestions,
                    controllers: _textControllers,
                    choiceAnswers: _choiceAnswers,
                    notesController: _notesController,
                    onChoiceSelected: (key, value) => setState(() => _choiceAnswers[key] = value),
                  ),
                  _ScheduleStep(
                    whenQuestion: _whenQuestion,
                    selectedWhen: _choiceAnswers[_whenKey],
                    onWhenSelected: (value) => setState(() => _choiceAnswers[_whenKey] = value),
                    address: _address,
                    latitude: _latitude,
                    longitude: _longitude,
                    onSetLocation: _setLocation,
                  ),
                  _BudgetStep(formKey: _budgetFormKey, controller: _offeredAmountController),
                ],
              ),
            ),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.xl),
              child: SahayogPrimaryButton(
                // Says where the button goes. "Continue" on the last step
                // left people unsure whether they were about to post.
                label: _step == 2 ? 'Check before posting' : 'Continue',
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared header for every step of the flow: back affordance, progress rail,
/// then the step's own title and subtitle.
class _FlowHeader extends StatelessWidget {
  const _FlowHeader({required this.step, required this.category, required this.onBack});

  final int step;
  final String category;
  final VoidCallback onBack;

  static const _titles = ['About the job', 'When and where', 'What you will pay'];
  static const _subtitles = [
    'Tell providers what the work involves.',
    'When you need it done, and where the work is.',
    'Name a price. Providers can accept it or suggest a different one.',
  ];

  @override
  Widget build(BuildContext context) {
    // With the keyboard up, the full header (back row, rail, title, subtitle)
    // plus the pinned Continue button leaves almost nothing for the form on a
    // short device. Collapse to the rail and the back row while typing.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Padding(
      padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SahayogCircleButton(icon: Icons.arrow_back_rounded, onPressed: onBack, semanticLabel: 'Back'),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  category,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text('Step ${step + 1} of $requestFlowStepCount', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SahayogStepProgress(stepCount: requestFlowStepCount, currentStep: step),
          if (!keyboardOpen) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(_titles[step], style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(_subtitles[step], style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _StepBody extends StatelessWidget {
  const _StepBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: AppSpacing.page.copyWith(bottom: AppSpacing.xxl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Text(text, style: Theme.of(context).textTheme.titleSmall),
          if (optional) ...[
            const SizedBox(width: 5),
            Text('(optional)', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _DetailsStep extends StatelessWidget {
  const _DetailsStep({
    required this.formKey,
    required this.questions,
    required this.controllers,
    required this.choiceAnswers,
    required this.notesController,
    required this.onChoiceSelected,
  });

  final GlobalKey<FormState> formKey;
  final List<RequestQuestion> questions;
  final Map<String, TextEditingController> controllers;
  final Map<String, String> choiceAnswers;
  final TextEditingController notesController;
  final void Function(String key, String value) onChoiceSelected;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: _StepBody(
        children: [
          for (final question in questions) ...[
            _QuestionField(
              question: question,
              controller: controllers[question.key],
              selected: choiceAnswers[question.key],
              onChoiceSelected: (value) => onChoiceSelected(question.key, value),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          const _FieldLabel('Photos of the job', optional: true),
          const _PhotoUploadZone(),
          const SizedBox(height: AppSpacing.xl),
          const _FieldLabel('Anything else the provider should know', optional: true),
          SahayogTextField(
            labelText: 'Anything else the provider should know',
            hintText: 'Access, parking, timings, or anything unusual...',
            controller: notesController,
            maxLines: 3,
          ),
        ],
      ),
    );
  }
}

/// The photo drop zone from the design, rendered in a deliberately muted
/// state: the backend has no object-storage upload pipeline yet (see
/// job_attachment_remote_data_source.dart), so this must not look like a
/// working control.
class _PhotoUploadZone extends StatelessWidget {
  const _PhotoUploadZone();

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppRadius.lgAll,
      onTap: () =>
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Photo uploads aren\'t available yet.'))),
      child: Container(
        height: 130,
        decoration: BoxDecoration(
          color: context.colors.surfaceSubtle,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: context.colors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: context.colors.primarySoft, borderRadius: AppRadius.mdAll),
              child: Icon(Icons.add_photo_alternate_outlined, color: context.colors.textMuted, size: 20),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Upload photos',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: context.colors.textMuted),
            ),
            const SizedBox(height: 2),
            Text('Coming soon', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ScheduleStep extends StatelessWidget {
  const _ScheduleStep({
    required this.whenQuestion,
    required this.selectedWhen,
    required this.onWhenSelected,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.onSetLocation,
  });

  final RequestQuestion? whenQuestion;
  final String? selectedWhen;
  final ValueChanged<String> onWhenSelected;
  final String? address;
  final double? latitude;
  final double? longitude;
  final VoidCallback onSetLocation;

  @override
  Widget build(BuildContext context) {
    final hasLocation = latitude != null && longitude != null;

    return _StepBody(
      children: [
        if (whenQuestion != null) ...[
          _FieldLabel(whenQuestion!.label),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final choice in whenQuestion!.choices ?? const <String>[])
                _ChoicePill(
                  label: choice,
                  selected: selectedWhen == choice,
                  onTap: () => onWhenSelected(choice),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
        const _FieldLabel('Where is the work?', optional: true),
        AppSurface(
          onTap: onSetLocation,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: hasLocation ? context.colors.primary.withValues(alpha: 0.1) : context.colors.primarySoft,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(
                  hasLocation ? Icons.place_rounded : Icons.add_location_alt_outlined,
                  color: context.colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasLocation ? 'Location set' : 'Set location',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      !hasLocation
                          ? 'Helps nearby providers find your job'
                          : (address?.isNotEmpty ?? false)
                          ? address!
                          : '${latitude!.toStringAsFixed(4)}, ${longitude!.toStringAsFixed(4)}',
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.colors.textMuted),
            ],
          ),
        ),
      ],
    );
  }
}

class _BudgetStep extends StatelessWidget {
  const _BudgetStep({required this.formKey, required this.controller});

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: _StepBody(
        children: [
          const _FieldLabel('How much will you pay for this job?'),
          SahayogTextField(
            labelText: 'How much will you pay for this job?',
            // Names both the currency and the fact that it is the whole job,
            // not an hourly rate — the two readings people actually differ on.
            hintText: 'Total for the whole job, in Rs.',
            controller: controller,
            icon: Icons.payments_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              final parsed = value == null ? null : double.tryParse(value);
              if (parsed == null || parsed <= 0) return 'Enter a valid amount greater than 0';
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(color: context.colors.primarySoft, borderRadius: AppRadius.lgAll),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, size: 18, color: context.colors.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'This is your starting offer for the whole job. A provider can take it at this '
                    'price, or suggest a different one with their reason — nothing is agreed until '
                    'you accept.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionField extends StatelessWidget {
  const _QuestionField({
    required this.question,
    required this.controller,
    required this.selected,
    required this.onChoiceSelected,
  });

  final RequestQuestion question;
  final TextEditingController? controller;
  final String? selected;
  final ValueChanged<String> onChoiceSelected;

  @override
  Widget build(BuildContext context) {
    if (question.choices != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldLabel(question.label),
          if (question.helpText != null) _HelpText(question.helpText!),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final choice in question.choices!)
                _ChoicePill(
                  label: choice,
                  selected: selected == choice,
                  onTap: () => onChoiceSelected(choice),
                ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(question.label),
        if (question.helpText != null) _HelpText(question.helpText!),
        SahayogTextField(
          labelText: question.label,
          // The question is already the heading above — repeating it inside
          // the field would print the same words twice. The hint instead
          // names the unit, so a number field never leaves the person
          // guessing what is being counted.
          hintText: question.unitHint ??
              (question.isNumeric ? 'Enter a number' : 'Type your answer'),
          controller: controller!,
          keyboardType: question.isNumeric ? TextInputType.number : TextInputType.text,
          maxLines: question.isNumeric ? 1 : 2,
        ),
      ],
    );
  }
}

/// A short clarifying line under a field label, for the cases where the
/// label alone can be read two ways.
class _HelpText extends StatelessWidget {
  const _HelpText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: selected ? context.colors.primary : context.colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: selected ? context.colors.primary : context.colors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : context.colors.textSecondary,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
