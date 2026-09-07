import 'package:sahayog_mobile/domain/entities/notification_summary.dart';

class NotificationSummaryModel extends NotificationSummary {
  const NotificationSummaryModel({
    required super.unreadTotal,
    required super.unreadMessages,
    required super.unreadByJob,
  });

  factory NotificationSummaryModel.fromJson(Map<String, dynamic> json) {
    final byJob = (json['unread_by_job'] as Map<String, dynamic>? ?? const {});
    return NotificationSummaryModel(
      unreadTotal: json['unread_total'] as int? ?? 0,
      unreadMessages: json['unread_messages'] as int? ?? 0,
      unreadByJob: {for (final entry in byJob.entries) entry.key: entry.value as int},
    );
  }
}
