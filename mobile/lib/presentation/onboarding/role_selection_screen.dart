import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';

/// Shown once, right after "Get Started" — establishes which of the two
/// account types the user is creating/signing into, so AuthScreen never
/// needs a hidden role dropdown. "I Need a Service" == CLIENT,
/// "I'm a Service Provider" == PROVIDER; those exact labels are used
/// consistently through registration too.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.page,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xxl),
              const Center(child: SahayogLogo(size: 62, showWordmark: false)),
              const SizedBox(height: AppSpacing.xxl),
              Text('Welcome to Sahayog', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'What brings you here?',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xxxl),
              _RoleCard(
                icon: Icons.home_outlined,
                title: 'I Need a Service',
                description: 'Find trusted people to help with your everyday needs.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AuthScreen(role: 'CLIENT')),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _RoleCard(
                icon: Icons.handyman_outlined,
                title: "I'm a Service Provider",
                description: 'Find local work and grow your services with Sahayog.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AuthScreen(role: 'PROVIDER')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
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
      radius: AppRadius.xl,
      shadows: AppShadows.raised,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: AppRadius.mdAll),
            child: Icon(icon, color: AppColors.accentBlue, size: 24),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(description, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(Icons.arrow_forward_rounded, color: AppColors.accentBlue, size: 19),
        ],
      ),
    );
  }
}
