import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/job_category.dart';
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
  final _askingPriceController = TextEditingController();

  String? _selectedCategory;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _askingPriceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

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
            category: _selectedCategory!,
            askingPrice: _askingPriceController.text.trim(),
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
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: jobCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (value) => setState(() => _selectedCategory = value),
                  validator: (value) => value == null ? 'Category is required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _askingPriceController,
                  decoration: const InputDecoration(labelText: 'Asking price'),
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
