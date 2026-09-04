import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// The standard search field. Sized and weighted as a primary entry point on
/// the client home, and as a filter everywhere else.
class SahayogSearchBar extends StatefulWidget {
  const SahayogSearchBar({
    super.key,
    required this.hintText,
    this.controller,
    this.onChanged,
    this.onTrailingTap,
    this.trailingIcon,
    this.focusNode,
    this.readOnly = false,
    this.onTap,
  });

  final String hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTrailingTap;
  final IconData? trailingIcon;
  final FocusNode? focusNode;

  /// For the home card, which navigates to the real search rather than
  /// accepting input in place.
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  State<SahayogSearchBar> createState() => _SahayogSearchBarState();
}

class _SahayogSearchBarState extends State<SahayogSearchBar> {
  late final FocusNode _node = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    _node.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final focused = _node.hasFocus;

    return TextField(
      controller: widget.controller,
      focusNode: _node,
      onChanged: widget.onChanged,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      style: Theme.of(context).textTheme.bodyLarge,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hintText,
        filled: true,
        fillColor: focused ? c.surface : c.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
        prefixIcon: Icon(Icons.search_rounded, color: focused ? c.primary : c.textMuted, size: 21),
        suffixIcon: widget.trailingIcon == null
            ? null
            : IconButton(
                onPressed: widget.onTrailingTap,
                icon: Icon(widget.trailingIcon, color: c.primary, size: 20),
              ),
        border: _border(c.border),
        enabledBorder: _border(c.border),
        focusedBorder: _border(c.primary, width: 1.5),
      ),
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1}) => OutlineInputBorder(
        borderRadius: AppRadius.inputAll,
        borderSide: BorderSide(color: color, width: width),
      );
}
