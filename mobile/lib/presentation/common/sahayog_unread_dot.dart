import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';

/// A "N new" pill for a job card.
///
/// It reads the server's unread summary for the signed-in account, so it
/// appears when there is genuinely a change this person hasn't seen,
/// survives a restart, disappears only once they have actually looked, and
/// can never be left over from whoever was signed in before. Nothing here
/// keeps local state, so a rebuild can neither invent nor erase it.
///
/// Says how many rather than just showing a dot: on a request list "2 new
/// updates" tells the client whether it is worth opening, and the nav bar
/// (which has no room for words) carries the plain dot instead.
class SahayogUnreadBadge extends ConsumerWidget {
  const SahayogUnreadBadge({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(notificationSummaryProvider).maybeWhen(
          data: (summary) => summary.unreadForJob(jobId),
          orElse: () => 0,
        );
    if (count == 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: context.colors.error,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        count == 1 ? '1 new update' : '$count new updates',
        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.3),
      ),
    );
  }
}
