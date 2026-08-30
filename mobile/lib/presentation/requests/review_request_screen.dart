import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';

/// Step 2 of the guided request flow: a plain-language summary before the
/// request is actually posted.
class ReviewRequestScreen extends ConsumerStatefulWidget {
  const ReviewRequestScreen({
    super.key,
    required this.category,
    required this.title,
    required this.description,
    required this.offeredAmount,
    this.latitude,
    this.longitude,
    this.address,
  });

  final Category category;
  final String title;
  final String description;
  final String offeredAmount;
  final double? latitude;
  final double? longitude;
  final String? address;

  @override
  ConsumerState<ReviewRequestScreen> createState() => _ReviewRequestScreenState();
}

class _ReviewRequestScreenState extends ConsumerState<ReviewRequestScreen> {
  bool _isSubmitting = false;
  String? _errorMessage;

  Future<void> _post() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final jobRepository = ref.read(jobRepositoryProvider);
      final job = await jobRepository.createJob(
        title: widget.title,
        description: widget.description.isEmpty ? widget.title : widget.description,
        categoryId: widget.category.id,
        offeredAmount: widget.offeredAmount,
        latitude: widget.latitude,
        longitude: widget.longitude,
        address: widget.address,
      );
      // Immediately publish — a request the client just reviewed and
      // confirmed should be visible to providers right away, not sit as an
      // invisible draft until some later, separate "publish" action.
      await jobRepository.publishJob(job.id);
      ref.invalidate(jobsProvider);
      ref.invalidate(myJobsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request posted!')));
        // NOT `route.isFirst` — this app has no named routes elsewhere, so
        // "first route in the whole Navigator history" is always the
        // pre-login OnboardingScreen (pushed by SplashScreen before login
        // ever happens), not the authenticated home. That popped straight
        // through AuthGate/ClientShell back to the marketing screen, which
        // looked exactly like being logged out even though the token was
        // still valid. Pop back to the named AuthGate route instead.
        Navigator.of(context).popUntil(ModalRoute.withName(AuthGate.routeName));
      }
    } catch (error) {
      setState(() => _errorMessage = 'Unable to post your request. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final parentName = categoriesAsync.maybeWhen(
      data: (categories) {
        if (widget.category.parentCategoryId == null) return null;
        for (final c in categories) {
          if (c.id == widget.category.parentCategoryId) return c.name;
        }
        return null;
      },
      orElse: () => null,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Review Request')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppTheme.screenPadding.add(const EdgeInsets.symmetric(vertical: 16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                parentName == null ? widget.category.name : '$parentName → ${widget.category.name}',
                style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (widget.description.isNotEmpty) ...[
                const Text('Description', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(widget.description, style: const TextStyle(color: AppColors.textMuted)),
                const SizedBox(height: 16),
              ],
              const Text('Offered price', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'Rs. ${widget.offeredAmount}',
                style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700, fontSize: 18),
              ),
              if (widget.latitude != null) ...[
                const SizedBox(height: 16),
                const Text('Location', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  widget.address?.isNotEmpty ?? false
                      ? widget.address!
                      : '${widget.latitude!.toStringAsFixed(4)}, ${widget.longitude!.toStringAsFixed(4)}',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
              ],
              const SizedBox(height: 28),
              SahayogPrimaryButton(label: 'Post Request', isLoading: _isSubmitting, onPressed: _post),
            ],
          ),
        ),
      ),
    );
  }
}
