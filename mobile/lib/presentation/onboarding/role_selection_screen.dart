import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';

/// Shown once, right after "Get Started" — establishes which of the two
/// account types the user is creating/signing into, so AuthScreen never
/// needs a hidden role dropdown. "I Need a Service" == CLIENT,
/// "I'm a Service Provider" == PROVIDER; those exact labels are used
/// consistently through registration too.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: AppTheme.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Center(child: SahayogLogo(size: 64, showWordmark: false)),
              const SizedBox(height: 24),
              Text(
                'Welcome to Sahayog',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'What brings you here?',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 15),
              ),
              const SizedBox(height: 32),
              _RoleCard(
                icon: Icons.home_outlined,
                title: 'I Need a Service',
                description: 'Find trusted people to help with your everyday needs.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AuthScreen(role: 'CLIENT')),
                ),
              ),
              const SizedBox(height: 16),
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
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: AppColors.surfaceTint, shape: BoxShape.circle),
                child: Icon(icon, color: AppColors.accentBlue, size: 28),
              ),
              const SizedBox(height: 14),
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
