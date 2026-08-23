import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';

class SubmitBidScreen extends ConsumerStatefulWidget {
  const SubmitBidScreen({super.key, required this.job});

  final Job job;

  @override
  ConsumerState<SubmitBidScreen> createState() => _SubmitBidScreenState();
}

class _SubmitBidScreenState extends ConsumerState<SubmitBidScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submitAmount(String amount) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(bidRepositoryProvider).submitBid(jobId: widget.job.id, amount: amount);
      ref.invalidate(jobsProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await _submitAmount(_amountController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text('Bid on ${widget.job.title}')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppTheme.screenPadding.add(const EdgeInsets.symmetric(vertical: 16)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(widget.job.description),
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: _isSubmitting ? null : () => _submitAmount(widget.job.askingPrice),
                  child: Text('Accept asking price (${widget.job.askingPrice})'),
                ),
                const SizedBox(height: 12),
                const Text('— or make a counter offer —'),
                const SizedBox(height: 12),
                SahayogTextField(
                  labelText: 'Bid amount',
                  controller: _amountController,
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
                SahayogPrimaryButton(label: 'Submit counter offer', isLoading: _isSubmitting, onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
