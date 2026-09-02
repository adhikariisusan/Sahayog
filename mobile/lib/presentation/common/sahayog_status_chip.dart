import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// Renders a raw backend status string (job or bid) as a small coloured
/// chip, with a human-readable label.
///
/// The backend's SCREAMING_SNAKE values are an API contract, not copy — the
/// label mapping lives here so no screen ever shows "BIDS_RECEIVED" to a
/// user. Labels are deliberately distinct from the Jobs/Pending/Accepted/
/// Completed tab names so a chip and a tab never read as the same control.
class SahayogStatusChip extends StatelessWidget {
  const SahayogStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        statusLabel(status),
        style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.2),
      ),
    );
  }
}

String statusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'DRAFT':
      return 'Draft';
    case 'PUBLISHED':
      return 'Open';
    case 'BIDS_RECEIVED':
      return 'Offers in';
    case 'PENDING':
      return 'Awaiting reply';
    case 'ACCEPTED':
      return 'Hired';
    case 'IN_PROGRESS':
      return 'In progress';
    case 'COMPLETED':
      return 'Done';
    case 'REJECTED':
      return 'Declined';
    case 'WITHDRAWN':
      return 'Withdrawn';
    case 'CANCELLED':
      return 'Cancelled';
    default:
      return status;
  }
}

Color statusColor(String status) {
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
      return AppColors.success;
    case 'REJECTED':
    case 'WITHDRAWN':
    case 'CANCELLED':
      return AppColors.error;
    default:
      return AppColors.textMuted;
  }
}
