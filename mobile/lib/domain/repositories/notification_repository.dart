import 'package:sahayog_mobile/domain/entities/app_notification.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotifications();

  Future<AppNotification> markAsRead(String notificationId);
}
