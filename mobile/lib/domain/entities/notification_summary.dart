/// Everything the app's unread indicators are drawn from, straight from the
/// server.
///
/// A red dot has to stand for a persisted, per-account fact: it survives a
/// restart, it clears only when the user genuinely looked at something, and
/// it can never carry over from the account that was signed in before —
/// none of which a widget-local boolean can promise.
class NotificationSummary {
  const NotificationSummary({
    required this.unreadTotal,
    required this.unreadMessages,
    required this.unreadByJob,
  });

  static const empty = NotificationSummary(
    unreadTotal: 0,
    unreadMessages: 0,
    unreadByJob: <String, int>{},
  );

  final int unreadTotal;
  final int unreadMessages;

  /// Job id -> unread job-progress updates for that job. Drives the dot on
  /// an individual job card.
  final Map<String, int> unreadByJob;

  bool get hasUnread => unreadTotal > 0;
  bool get hasUnreadMessages => unreadMessages > 0;

  int unreadForJob(String jobId) => unreadByJob[jobId] ?? 0;
  bool hasUnreadForJob(String jobId) => unreadForJob(jobId) > 0;
}
