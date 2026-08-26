import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

class SahayogSearchBar extends StatelessWidget {
  const SahayogSearchBar({super.key, required this.hintText, this.controller, this.onChanged});

  final String hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: AppColors.textMuted),
        prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
      ),
    );
  }
}
