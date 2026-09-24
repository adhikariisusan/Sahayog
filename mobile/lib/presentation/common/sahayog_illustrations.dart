import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// On-brand empty-state illustrations, composed from the same shapes/icons
/// vocabulary `SahayogLogo` and `OnboardingScreen`'s service bubbles
/// already use — no image asset or SVG package, since the repo doesn't
/// ship illustration assets and this stays a themed, animatable widget
/// tree rather than a static picture.
///
/// A person looking out for work, next to a signpost — the empty state
/// for a provider's job feed genuinely having nothing open right now.
class JobsEmptyIllustration extends StatelessWidget {
  const JobsEmptyIllustration({super.key, this.size = 168});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SizedBox(
      width: size,
      height: size * 0.82,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The soft rounded backdrop every empty-state card in the
          // reference sheet shares.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: c.headerWash,
                ),
                borderRadius: BorderRadius.circular(size * 0.34),
              ),
            ),
          ),
          Positioned(
            left: size * 0.10,
            top: size * 0.10,
            child: _PersonBadge(diameter: size * 0.5, color: c.primary, surface: c.surface),
          ),
          Positioned(
            left: size * 0.04,
            bottom: size * 0.06,
            child: _IconBadge(
              diameter: size * 0.24,
              color: c.coin,
              icon: Icons.work_outline_rounded,
              ring: c.surface,
            ),
          ),
          Positioned(
            right: size * 0.06,
            top: size * 0.08,
            child: _Signpost(height: size * 0.62, primary: c.primary, coin: c.coin, post: c.border),
          ),
        ],
      ),
    );
  }
}

class _PersonBadge extends StatelessWidget {
  const _PersonBadge({required this.diameter, required this.color, required this.surface});

  final double diameter;
  final Color color;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: surface,
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.22), width: diameter * 0.045),
        boxShadow: AppShadows.card(context),
      ),
      child: Icon(Icons.person_search_rounded, color: color, size: diameter * 0.52),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.diameter,
    required this.color,
    required this.icon,
    required this.ring,
  });

  final double diameter;
  final Color color;
  final IconData icon;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: ring, width: 3)),
      child: Icon(icon, color: Colors.white, size: diameter * 0.5),
    );
  }
}

/// Two stacked signs on a post — "JOBS" / "THIS WAY", the detail that
/// makes the reference illustration read as job-hunting rather than a
/// generic empty box.
class _Signpost extends StatelessWidget {
  const _Signpost({required this.height, required this.primary, required this.coin, required this.post});

  final double height;
  final Color primary;
  final Color coin;
  final Color post;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _SignChip(label: 'JOBS', color: coin),
          const SizedBox(height: 5),
          _SignChip(label: 'THIS WAY', color: primary),
          const SizedBox(height: 2),
          Container(width: 3, height: height * 0.32, color: post),
        ],
      ),
    );
  }
}

class _SignChip extends StatelessWidget {
  const _SignChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
