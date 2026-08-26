import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

class SahayogSectionHeader extends StatelessWidget {
  const SahayogSectionHeader({super.key, required this.title, this.onViewAll});

  final String title;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
            child: const Text('View All', style: TextStyle(color: AppColors.accentBlue, fontSize: 13)),
          ),
      ],
    );
  }
}
