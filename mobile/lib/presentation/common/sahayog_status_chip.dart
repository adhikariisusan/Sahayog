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
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Plain words for a raw backend status.
///
/// The wording is chosen so a person can tell what is happening and who is
/// holding it up, without knowing the state machine. In particular
/// COMPLETED reads as "Awaiting payment", not "Done": the work is finished
/// but the provider has not been paid, and calling that "Done" is what made
/// a job look closed while somebody was still owed money.
String statusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'DRAFT':
      return 'Not posted';
    case 'PUBLISHED':
      return 'Open';
    case 'BIDS_RECEIVED':
      return 'Offers in';
    case 'PENDING':
      return 'Awaiting reply';
    case 'ACCEPTED':
      return 'Hired';
    case 'IN_PROGRESS':
      return 'Working';
    // Not "Done". The work is finished but the provider has not been paid,
    // and the job is not over until they confirm they have been. Calling
    // this "Done" is what made a job look closed while money was still owed.
    case 'COMPLETED':
      return 'To be paid';
    case 'CLOSED':
      return 'Paid';
    case 'REJECTED':
      return 'Declined';
    case 'SUPERSEDED':
      return 'Replaced';
    case 'WITHDRAWN':
      return 'Withdrawn';
    case 'CANCELLED':
      return 'Cancelled';
    case 'DISPUTED':
      return 'Disputed';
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
    // Amber, not green: the work is done but somebody is still waiting to
    // be paid, so this is "waiting on someone", not "finished well".
    case 'COMPLETED':
      return c.warning;
    case 'CLOSED':
      return c.verified;
    case 'REJECTED':
    case 'WITHDRAWN':
    case 'CANCELLED':
    case 'DISPUTED':
      return c.error;
    case 'SUPERSEDED':
      return c.textMuted;
    default:
      return c.textMuted;
  }
}
