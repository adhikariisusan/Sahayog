import 'package:flutter/material.dart';

/// Sahayog's primary call-to-action. Renders a real [FilledButton] (styled
/// globally by `AppTheme.light`) so widget tests that look up
/// `find.widgetWithText(FilledButton, ...)` keep working unchanged — this
/// only adds the shared busy-spinner behavior on top.
class SahayogPrimaryButton extends StatelessWidget {
  const SahayogPrimaryButton({super.key, required this.label, required this.onPressed, this.isLoading = false});

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Text(label),
    );
  }
}
