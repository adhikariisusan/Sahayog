import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/requests/request_form_specs.dart';
import 'package:sahayog_mobile/presentation/requests/review_request_screen.dart';

/// Step 1 of the guided request flow: category-specific questions plus an
/// offered price, composed into the plain title/description/offered_amount
/// the backend's Job model actually accepts (see request_form_specs.dart).
class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({super.key, required this.category, this.parentSlug});

  final Category category;
  final String? parentSlug;

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _offeredAmountController = TextEditingController();
  late final RequestFormSpec _spec;
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, String> _choiceAnswers = {};

  double? _latitude;
  double? _longitude;
  String? _address;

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
    _offeredAmountController.dispose();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;

    final lines = <String>[];
    for (final question in _spec.questions) {
      final answer = question.choices != null
          ? _choiceAnswers[question.key]
          : _textControllers[question.key]?.text.trim();
      if (answer != null && answer.isNotEmpty) {
        lines.add('${question.label}: $answer');
      }
    }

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
        title: const Text('Set Location'),
        content: Form(
          key: dialogFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SahayogTextField(labelText: 'Address (optional)', controller: addressController),
              const SizedBox(height: 12),
              SahayogTextField(
                labelText: 'Latitude',
                controller: latController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
              ),
              const SizedBox(height: 12),
              SahayogTextField(
                labelText: 'Longitude',
                controller: lngController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
              ),
            ],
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.category.name)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppTheme.screenPadding.add(const EdgeInsets.symmetric(vertical: 16)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final question in _spec.questions) ...[
                  _QuestionField(
                    question: question,
                    controller: _textControllers[question.key],
                    selected: _choiceAnswers[question.key],
                    onChoiceSelected: (value) => setState(() => _choiceAnswers[question.key] = value),
                  ),
                  const SizedBox(height: 16),
                ],
                SahayogTextField(
                  labelText: 'Your offered price',
                  controller: _offeredAmountController,
                  icon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (value) {
                    final parsed = value == null ? null : double.tryParse(value);
                    if (parsed == null || parsed <= 0) return 'Enter a valid amount greater than 0';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _setLocation,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    _latitude == null
                        ? 'Set Location'
                        : (_address?.isNotEmpty ?? false)
                        ? _address!
                        : '${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Photo uploads aren\'t available yet.')),
                  ),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Add Photos'),
                ),
                const SizedBox(height: 24),
                SahayogPrimaryButton(label: 'Continue', onPressed: _continue),
              ],
            ),
          ),
        ),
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
          Text(question.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final choice in question.choices!)
                ChoiceChip(
                  label: Text(choice),
                  selected: selected == choice,
                  onSelected: (_) => onChoiceSelected(choice),
                  selectedColor: AppColors.accentBlue,
                  labelStyle: TextStyle(color: selected == choice ? Colors.white : AppColors.textPrimary),
                  backgroundColor: AppColors.fieldFill,
                  side: BorderSide.none,
                ),
            ],
          ),
        ],
      );
    }

    return SahayogTextField(
      labelText: question.label,
      controller: controller!,
      keyboardType: question.isNumeric ? TextInputType.number : TextInputType.text,
    );
  }
}
