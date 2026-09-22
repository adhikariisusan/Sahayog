import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// The only social sign-in option — Google. Facebook and Apple were
/// removed (2026-09-23, scope decision): neither ever had a real OAuth
/// integration (no client IDs, no backend social-auth endpoints), and
/// `project-overview.md` never asked for them, so rather than keep two
/// honest-but-permanent "isn't set up yet" placeholders, they're gone.
/// One full-width outlined button, same width as the primary button above
/// it (both stretch from the parent Column's `CrossAxisAlignment.stretch`),
/// rather than a small centered circle — a single option reads as
/// deliberate, not as a row with two entries missing.
class SocialLoginButtons extends StatelessWidget {
  const SocialLoginButtons({super.key, this.onGoogleTap});

  final VoidCallback? onGoogleTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onGoogleTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'G',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.colors.primary),
          ),
          const SizedBox(width: 10),
          const Text('Continue with Google'),
        ],
      ),
    );
  }
}
