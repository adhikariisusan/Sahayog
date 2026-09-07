import 'package:sahayog_mobile/data/datasources/notification_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/domain/entities/notification_summary.dart';
import 'package:sahayog_mobile/domain/repositories/notification_repository.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl(this._remoteDataSource);

  final NotificationRemoteDataSource _remoteDataSource;

  @override
  Future<List<AppNotification>> getNotifications() => _remoteDataSource.fetchNotifications();

  @override
  Future<NotificationSummary> getSummary() => _remoteDataSource.fetchSummary();

  @override
  Future<NotificationSummary> markJobRead(String jobId) => _remoteDataSource.markRead(jobId: jobId);

  @override
  Future<NotificationSummary> markAllRead() => _remoteDataSource.markRead(all: true);

  @override
  Future<AppNotification> markAsRead(String notificationId) => _remoteDataSource.markAsRead(notificationId);
}
