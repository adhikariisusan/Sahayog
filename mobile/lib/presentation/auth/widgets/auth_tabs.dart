import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// The Login / Sign Up toggle on [AuthScreen]. Purely a styled control —
/// [AuthScreen] still owns `_isRegistering` and drives the form itself.
///
/// A sliding pill rather than underlined tabs: it reads as a single
/// two-state switch, which is what this actually is.
class AuthTabs extends StatelessWidget {
  const AuthTabs({super.key, required this.isRegistering, required this.onChanged});

  final bool isRegistering;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: context.colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: context.colors.borderSoft),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Tab(label: 'Login', selected: !isRegistering, onTap: () => onChanged(false)),
          ),
          Expanded(
            child: _Tab(label: 'Sign Up', selected: isRegistering, onTap: () => onChanged(true)),
          ),
        ],
      ),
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
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? context.colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: selected ? AppShadows.card(context) : AppShadows.none,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: selected ? context.colors.primary : context.colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
