import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// Renders a raw backend status string as a small labelled chip.
///
/// The backend's SCREAMING_SNAKE values are an API contract, not copy, so the
/// label mapping lives here and no screen ever shows "BIDS_RECEIVED" to a
/// user. Labels are deliberately distinct from the Jobs/Pending/Accepted/
/// Completed tab names so a chip and a tab never read as the same control.
class SahayogStatusChip extends StatelessWidget {
  const SahayogStatusChip({super.key, required this.status, this.compact = false});

  final String status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(context, status);
    final label = statusLabel(status);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? AppSpacing.sm : AppSpacing.md, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        // Status is never signalled by colour alone — the word carries it,
        // which matters for colour-blind users and in high-contrast modes.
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

/// Sage means "live and actionable"; amber means "waiting on someone"; teal
/// means "finished well"; red means "stopped".
Color statusColor(BuildContext context, String status) {
  final c = context.colors;
  switch (status.toUpperCase()) {
    case 'DRAFT':
      return c.textMuted;
    case 'PUBLISHED':
    case 'BIDS_RECEIVED':
      return c.primary;
    case 'PENDING':
      return c.warning;
    case 'ACCEPTED':
    case 'IN_PROGRESS':
      return c.info;
    case 'COMPLETED':
      return c.verified;
    case 'REJECTED':
    case 'WITHDRAWN':
    case 'CANCELLED':
      return c.error;
    default:
      return c.textMuted;
  }
}
