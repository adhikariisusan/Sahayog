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
///
/// Redesigned 2026-09-23 from a row of two small cards to two big tiles
/// that split the remaining screen: this is the one decision the whole
/// rest of the app hangs off, so it earns the space rather than sharing a
/// screen with anything else. Each tile carries its own accent color
/// (brand sage for the client path, the existing coin/amber accent for the
/// provider path — money-adjacent, not a new color invented for this
/// screen) so the two destinations read as genuinely different, not as
/// two rows with the same template.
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
              const SizedBox(height: AppSpacing.lg),
              const Center(child: SahayogLogo(size: 48, showWordmark: false)),
              const SizedBox(height: AppSpacing.lg),
              Text('Welcome to Sahayog', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text('What brings you here?', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _BigRoleTile(
                        icon: Icons.home_rounded,
                        title: 'I Need a Service',
                        description: 'Find trusted people to help with your everyday needs.',
                        accent: context.colors.primary,
                        tint: context.colors.primarySoft,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AuthScreen(role: 'CLIENT')),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Expanded(
                      child: _BigRoleTile(
                        icon: Icons.handyman_rounded,
                        title: "I'm a Service Provider",
                        description: 'Find local work and grow your services with Sahayog.',
                        accent: context.colors.coin,
                        tint: context.colors.coin.withValues(alpha: 0.14),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AuthScreen(role: 'PROVIDER')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigRoleTile extends StatelessWidget {
  const _BigRoleTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSurface(
      onTap: onTap,
      radius: AppRadius.xl,
      level: SurfaceLevel.elevated,
      color: tint,
      border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.5),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.18), shape: BoxShape.circle),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(description, style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Get started',
                style: theme.textTheme.bodySmall?.copyWith(color: accent, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded, color: accent, size: 15),
            ],
          ),
        ],
      ),
    );
  }
}
