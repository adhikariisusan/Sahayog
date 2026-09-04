import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// The key a [SahayogTextField] registers under, derived from its label.
String fieldKeyFor(String label) => 'sahayogField:$label';

/// A labelled form field.
///
/// The label sits *above* the input rather than floating inside it: a
/// placeholder disappears the moment someone starts typing, which leaves
/// people re-reading a half-filled form to work out what each box was for.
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
    this.showLabelAbove = true,
    this.helperText,
    this.onSubmitted,
  });

  final String labelText;

  /// Placeholder inside the field. When [showLabelAbove] is on, this is what
  /// the field shows — the label lives above it.
  final String? hintText;

  final TextEditingController controller;
  final IconData? icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final int maxLines;
  final bool showLabelAbove;
  final String? helperText;
  final ValueChanged<String>? onSubmitted;

  @override
  State<SahayogTextField> createState() => _SahayogTextFieldState();
}

class _SahayogTextFieldState extends State<SahayogTextField> {
  late bool _obscured = widget.obscureText;
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Redraw so the label above picks up the focus colour with the border.
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);

    final field = TextFormField(
      // A stable identity for the field, since the visible label is now a
      // sibling above the input rather than a child of it. Also what widget
      // tests address the field by.
      key: ValueKey(fieldKeyFor(widget.labelText)),
      controller: widget.controller,
      focusNode: _focusNode,
      obscureText: _obscured,
      keyboardType: widget.keyboardType,
      validator: widget.validator,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      style: theme.textTheme.bodyLarge,
      decoration: InputDecoration(
        // With the label rendered above, repeating it inside would print the
        // same words twice on screen.
        labelText: widget.showLabelAbove ? null : widget.labelText,
        // With the label above, falling back to it as the placeholder would
        // print the same words twice in the same control.
        hintText: widget.hintText,
        helperText: widget.helperText,
        helperStyle: theme.textTheme.bodySmall,
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20, color: c.textMuted),
        suffixIcon: widget.obscureText
            ? IconButton(
                icon: Icon(
                  _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 20,
                  color: c.textMuted,
                ),
                tooltip: _obscured ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscured = !_obscured),
              )
            : null,
      ),
    );

    // The label is visually outside the input, so the input still has to
    // carry it for screen readers — otherwise the two are read as unrelated.
    final labelled = Semantics(label: widget.labelText, textField: true, child: field);

    if (!widget.showLabelAbove) return labelled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm, left: 2),
          child: Text(
            widget.labelText,
            style: theme.textTheme.labelLarge?.copyWith(
              fontSize: 13.5,
              color: _focusNode.hasFocus ? c.primary : c.textSecondary,
            ),
          ),
        ),
        labelled,
      ],
    );
  }
}
