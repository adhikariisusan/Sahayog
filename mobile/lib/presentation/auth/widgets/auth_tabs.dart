import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// The Login / Sign Up tab header on [AuthScreen]. Purely a styled toggle —
/// [AuthScreen] still owns `_isRegistering` and drives the form itself.
class AuthTabs extends StatelessWidget {
  const AuthTabs({super.key, required this.isRegistering, required this.onChanged});

  final bool isRegistering;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Tab(label: 'Login', selected: !isRegistering, onTap: () => onChanged(false))),
        Expanded(child: _Tab(label: 'Sign Up', selected: isRegistering, onTap: () => onChanged(true))),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.accentBlue : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Container(height: 2, width: double.infinity, color: selected ? AppColors.accentBlue : AppColors.border),
        ],
      ),
    );
  }
}
