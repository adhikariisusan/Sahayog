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
    this.hintText,
    this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.textInputAction,
    this.maxLines = 1,
  });

  final String labelText;

  /// When set, the field shows this as placeholder text and drops the
  /// floating label — for forms that already label the field above it, so
  /// the same words don't appear twice on screen.
  final String? hintText;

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
        labelText: widget.hintText == null ? widget.labelText : null,
        hintText: widget.hintText,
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
