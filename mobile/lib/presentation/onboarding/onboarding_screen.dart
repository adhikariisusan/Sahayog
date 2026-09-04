import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/onboarding/role_selection_screen.dart';

/// The "Get Started" screen shown once per logged-out session, right after
/// the splash. Static marketing content; "Get Started" is the only exit.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.page,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.xl),
                      const Center(child: SahayogLogo(size: 66)),
                      const SizedBox(height: AppSpacing.xxl),
                      const _ServiceIllustration(),
                      const SizedBox(height: AppSpacing.xxl),
                      Text(
                        'Everyday help,\nfrom people you can trust.',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      const _FeatureRow(
                        icon: Icons.grid_view_rounded,
                        title: 'All services, one app',
                        description: 'Cleaning, cooking, repairs, moving and more.',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const _FeatureRow(
                        icon: Icons.verified_user_outlined,
                        title: 'Agree the price first',
                        description: 'Offer what you want to pay, or take a suggestion.',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const _FeatureRow(
                        icon: Icons.bolt_rounded,
                        title: 'Booked in a few taps',
                        description: 'Describe the job and nearby providers respond.',
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              ),
              SahayogPrimaryButton(
                label: 'Get Started',
                onPressed: () =>
                    Navigator.of(context)
                        .pushReplacement(MaterialPageRoute(builder: (_) => const RoleSelectionScreen())),
              ),
              const SizedBox(height: AppSpacing.lg),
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
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: highlighted ? context.colors.coin : context.colors.surface,
        shape: BoxShape.circle,
        boxShadow: AppShadows.card(context),
        border: Border.all(color: highlighted ? context.colors.coin : context.colors.borderSoft),
      ),
      child: Icon(icon, color: highlighted ? Colors.white : context.colors.primary, size: 25),
    );

    return Container(
      height: 156,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.colors.headerWash,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          bubble(Icons.cleaning_services_outlined),
          bubble(Icons.handyman_outlined, highlighted: true),
          bubble(Icons.local_shipping_outlined),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.title, required this.description});

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.mdAll),
          child: Icon(icon, size: 19, color: context.colors.primary),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 1),
              Text(description, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
