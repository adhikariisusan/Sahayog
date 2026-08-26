/// Named `AppNotification` rather than `Notification` to avoid clashing
/// with Flutter's own `Notification` class.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    this.referenceId,
  });

  final String id;

  /// Raw backend value (e.g. "OFFER_RECEIVED", "JOB_COMPLETED",
  /// "COINS_EARNED").
  final String type;
  final String title;
  final String body;
  final String? referenceId;
  final bool isRead;
}
