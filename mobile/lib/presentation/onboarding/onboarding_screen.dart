import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/onboarding/role_selection_screen.dart';

/// The "Get Started" screen shown once per logged-out session, right after
/// the splash. Static marketing content; "Get Started" is the only exit.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: AppTheme.screenPadding,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      const SahayogLogo(size: 72),
                      const SizedBox(height: 28),
                      const _ServiceIllustration(),
                      const SizedBox(height: 28),
                      const _FeatureRow(
                        number: '01',
                        title: 'All Services,\nOne App',
                        description: 'Book trusted professionals for your home and personal needs.',
                      ),
                      const SizedBox(height: 18),
                      const _FeatureRow(
                        number: '02',
                        title: 'Trusted Professionals,\nQuality Service',
                        description: 'Verified experts, on-time service and 100% satisfaction.',
                      ),
                      const SizedBox(height: 18),
                      const _FeatureRow(
                        number: '03',
                        title: 'Easy Booking,\nHassle Free',
                        description: 'Book in a few taps and relax while we take care of the rest.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: SahayogPrimaryButton(
                  label: 'Get Started',
                  onPressed: () => Navigator.of(
                    context,
                  ).pushReplacement(MaterialPageRoute(builder: (_) => const RoleSelectionScreen())),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceIllustration extends StatelessWidget {
  const _ServiceIllustration();

  @override
  Widget build(BuildContext context) {
    Widget bubble(IconData icon, {bool highlighted = false}) => Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: highlighted ? AppColors.gold : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.25)),
      ),
      child: Icon(icon, color: highlighted ? Colors.white : AppColors.accentBlue),
    );

    return Container(
      height: 150,
      width: double.infinity,
      decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: BorderRadius.circular(24)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          bubble(Icons.person_outline),
          bubble(Icons.handyman_outlined, highlighted: true),
          bubble(Icons.calendar_month_outlined),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.number, required this.title, required this.description});

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: BorderRadius.circular(10)),
          child: Text(
            number,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentBlue),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(description, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}
