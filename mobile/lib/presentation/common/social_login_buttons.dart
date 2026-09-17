import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// Google/Facebook/Apple row for the reference design. Facebook and Apple
/// have no OAuth integration configured (no client IDs, no backend
/// social-auth endpoints), so those two are deliberately not wired to any
/// auth flow — per the "don't fake features" constraint, tapping one is
/// honest about that rather than pretending to sign the user in. Google is
/// real when [onGoogleTap] is supplied.
class SocialLoginButtons extends StatelessWidget {
  const SocialLoginButtons({super.key, this.onGoogleTap});

  final VoidCallback? onGoogleTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _SocialButton(label: 'G', onTap: onGoogleTap ?? () => _notAvailable(context, 'Google')),
        const SizedBox(width: 16),
        _SocialButton(icon: Icons.facebook, onTap: () => _notAvailable(context, 'Facebook')),
        const SizedBox(width: 16),
        _SocialButton(icon: Icons.apple, onTap: () => _notAvailable(context, 'Apple')),
      ],
    );
  }

  static void _notAvailable(BuildContext context, String provider) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$provider sign-in isn\'t set up yet.')));
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({this.icon, this.label, required this.onTap});

  final IconData? icon;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: context.colors.border),
        ),
        alignment: Alignment.center,
        child: icon != null
            ? Icon(icon, color: context.colors.textPrimary)
            : Text(label!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
