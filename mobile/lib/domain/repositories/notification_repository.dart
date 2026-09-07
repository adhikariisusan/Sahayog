import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/domain/entities/notification_summary.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotifications();

  /// The unread state every red dot in the app is drawn from.
  Future<NotificationSummary> getSummary();

  /// Marks the updates for one job as read — what "the user opened this job
  /// and saw what changed" actually means.
  Future<NotificationSummary> markJobRead(String jobId);

  Future<NotificationSummary> markAllRead();

  Future<AppNotification> markAsRead(String notificationId);
}
