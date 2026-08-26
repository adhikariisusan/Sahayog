import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';

class CreateJobScreen extends ConsumerStatefulWidget {
  const CreateJobScreen({super.key});

  @override
  ConsumerState<CreateJobScreen> createState() => _CreateJobScreenState();
}

class _CreateJobScreenState extends ConsumerState<CreateJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _offeredAmountController = TextEditingController();

  // Placeholder category selection until a real picker screen is designed —
  // this project is explicitly deferring category UI to a later phase, but
  // the backend now requires a category_id at job creation.
  String? _selectedCategoryId;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _offeredAmountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      setState(() => _errorMessage = 'Please select a category.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(jobRepositoryProvider)
          .createJob(
            title: _titleController.text.trim(),
            description: _descriptionController.text.trim(),
            categoryId: _selectedCategoryId!,
            offeredAmount: _offeredAmountController.text.trim(),
          );
      ref.invalidate(jobsProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Create job')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppTheme.screenPadding.add(const EdgeInsets.symmetric(vertical: 16)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SahayogTextField(
                  labelText: 'Title',
                  controller: _titleController,
                  icon: Icons.title_outlined,
                  validator: (value) => (value == null || value.isEmpty) ? 'Title is required' : null,
                ),
                const SizedBox(height: 14),
                SahayogTextField(
                  labelText: 'Description',
                  controller: _descriptionController,
                  icon: Icons.notes_outlined,
                  maxLines: 3,
                  validator: (value) => (value == null || value.isEmpty) ? 'Description is required' : null,
                ),
                const SizedBox(height: 14),
                categoriesAsync.when(
                  data: (categories) => DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final category in categories)
                        DropdownMenuItem(value: category.id, child: Text(category.name)),
                    ],
                    onChanged: (value) => setState(() => _selectedCategoryId = value),
                    validator: (value) => value == null ? 'Category is required' : null,
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stackTrace) => Text(
                    'Failed to load categories: $error',
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
                const SizedBox(height: 14),
                SahayogTextField(
                  labelText: 'Offered amount',
                  controller: _offeredAmountController,
                  icon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (value) {
                    final parsed = value == null ? null : double.tryParse(value);
                    if (parsed == null || parsed <= 0) return 'Enter a valid amount greater than 0';
                    return null;
                  },
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 24),
                SahayogPrimaryButton(label: 'Create job', isLoading: _isSubmitting, onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
