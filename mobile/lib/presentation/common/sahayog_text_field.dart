import 'package:flutter/material.dart';

/// Sahayog's standard rounded input field: a thin wrapper around
/// [TextFormField] that adds a leading icon and, for passwords, a
/// visibility toggle — the actual styling comes from
/// [AppTheme.light]'s `inputDecorationTheme`, so this stays presentational
/// and never touches validation or submission logic.
class SahayogTextField extends StatefulWidget {
  const SahayogTextField({
    super.key,
    required this.labelText,
    required this.controller,
    this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.textInputAction,
    this.maxLines = 1,
  });

  final String labelText;
  final TextEditingController controller;
  final IconData? icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final int maxLines;

  @override
  State<SahayogTextField> createState() => _SahayogTextFieldState();
}

class _SahayogTextFieldState extends State<SahayogTextField> {
  late bool _obscured = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscured,
      keyboardType: widget.keyboardType,
      validator: widget.validator,
      textInputAction: widget.textInputAction,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      decoration: InputDecoration(
        labelText: widget.labelText,
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20),
        suffixIcon: widget.obscureText
            ? IconButton(
                icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                onPressed: () => setState(() => _obscured = !_obscured),
              )
            : null,
      ),
    );
  }
}
