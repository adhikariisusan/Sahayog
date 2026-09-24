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
/// Redesigned 2026-09-24 to match a supplied reference layout: a fixed-
/// height card per role (icon + chevron header, description, a
/// left-aligned "Continue" pill, a faint corner motif) rather than the
/// previous two-tiles-filling-the-screen layout — stacked in a scroll
/// view so nothing clips on a short device.
///
/// Two deliberate departures from that reference, both correctness calls
/// rather than style choices: no "Skip" affordance (this app has no
/// anonymous/browsing mode to skip *to* — a role is required before
/// AuthScreen), and no "you can change this later" note (false here —
/// role is permanent once an account exists; see AuthScreen's docs).
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.page.copyWith(top: AppSpacing.xl, bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SahayogLogo(size: 56)),
              const SizedBox(height: AppSpacing.xxl),
              Text(
                'How can Sahayog help you?',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Choose how you want to get started',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xxl),
              _RoleCard(
                icon: Icons.home_rounded,
                title: 'I Need a Service',
                description:
                    'Find trusted people to help with your everyday needs — from home '
                    'repairs to cleaning, moving and more.',
                accent: context.colors.primary,
                onAccent: context.colors.onPrimary,
                tint: context.colors.primarySoft,
                cornerMotif: Icons.home_rounded,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AuthScreen(role: 'CLIENT')),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _RoleCard(
                icon: Icons.handyman_rounded,
                title: "I'm a Service Provider",
                description:
                    'Find local work, grow your skills and build your business with Sahayog.',
                accent: context.colors.coin,
                onAccent: Colors.white,
                tint: context.colors.coin.withValues(alpha: 0.14),
                cornerMotif: Icons.engineering_rounded,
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
    required this.accent,
    required this.onAccent,
    required this.tint,
    required this.cornerMotif,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;

  /// Text/icon color for content sitting directly on [accent].
  final Color onAccent;
  final Color tint;
  final IconData cornerMotif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The corner motif below sits at a negative offset, clipped to the
    // card's own rounded corners — done on an inner ClipRRect, not by
    // wrapping AppSurface itself, so its drop shadow (SurfaceLevel.elevated)
    // still renders outside the shape instead of being cropped with it.
    return AppSurface(
      onTap: onTap,
      radius: AppRadius.xl,
      level: SurfaceLevel.elevated,
      color: tint,
      border: Border.all(color: accent.withValues(alpha: 0.3), width: 1.5),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.xlAll,
        child: Stack(
          children: [
            // A large, faint corner motif — the reference's small
            // house/worker illustration, approximated with an existing
            // icon rather than a new asset.
            Positioned(
              right: -14,
              bottom: -14,
              child: Icon(cornerMotif, size: 92, color: accent.withValues(alpha: 0.1)),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), shape: BoxShape.circle),
                        child: Icon(icon, color: accent, size: 23),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(title, style: theme.textTheme.titleLarge),
                        ),
                      ),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), shape: BoxShape.circle),
                        child: Icon(Icons.chevron_right_rounded, color: accent, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(description, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: AppSpacing.lg),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ElevatedButton(
                      onPressed: onTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: onAccent,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
                        shape: RoundedRectangleBorder(borderRadius: AppRadius.buttonAll),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Continue', style: TextStyle(fontWeight: FontWeight.w600)),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 17),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
