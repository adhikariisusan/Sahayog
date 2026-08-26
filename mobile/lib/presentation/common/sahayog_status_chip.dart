import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// Renders a raw backend status string (job or bid) as a colored chip.
/// Kept as one shared mapping so every screen colors the same status the
/// same way.
class SahayogStatusChip extends StatelessWidget {
  const SahayogStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  Color _colorFor(String status) {
    switch (status.toUpperCase()) {
      case 'DRAFT':
        return AppColors.textMuted;
      case 'PUBLISHED':
      case 'BIDS_RECEIVED':
      case 'PENDING':
        return AppColors.accentBlue;
      case 'ACCEPTED':
      case 'IN_PROGRESS':
        return AppColors.gold;
      case 'COMPLETED':
        return const Color(0xFF2E9E5B);
      case 'REJECTED':
      case 'WITHDRAWN':
      case 'CANCELLED':
        return AppColors.error;
      default:
        return AppColors.textMuted;
    }
  }
}
