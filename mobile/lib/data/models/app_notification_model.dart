import 'package:sahayog_mobile/domain/entities/app_notification.dart';

class AppNotificationModel extends AppNotification {
  const AppNotificationModel({
    required super.id,
    required super.type,
    required super.title,
    required super.body,
    required super.isRead,
    super.referenceId,
  });

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    return AppNotificationModel(
      id: json['id'].toString(),
      type: json['type'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      referenceId: json['reference_id']?.toString(),
      isRead: json['is_read'] as bool,
    );
  }
}
