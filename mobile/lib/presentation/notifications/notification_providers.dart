import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/notification_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/notification_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/domain/entities/notification_summary.dart';
import 'package:sahayog_mobile/domain/repositories/notification_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final notificationRemoteDataSourceProvider = Provider<NotificationRemoteDataSource>((ref) {
  return NotificationRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(ref.watch(notificationRemoteDataSourceProvider));
});

final notificationsProvider = FutureProvider<List<AppNotification>>((ref) {
  return ref.watch(notificationRepositoryProvider).getNotifications();
});

/// The single source of truth for every unread indicator in the app.
///
/// Comes from the server, scoped to the signed-in account, so a dot means
/// there is genuinely something this user hasn't seen: it survives a
/// restart, it does not reappear because a widget rebuilt, and it cannot be
/// left over from whoever was signed in before. Invalidate it after
/// anything that changes read state.
final notificationSummaryProvider = FutureProvider<NotificationSummary>((ref) {
  return ref.watch(notificationRepositoryProvider).getSummary();
});

/// Marks everything about `jobId` as read — call it when the user actually
/// opens that job's details, which is what "they have seen it" means.
Future<void> markJobUpdatesRead(WidgetRef ref, String jobId) async {
  try {
    await ref.read(notificationRepositoryProvider).markJobRead(jobId);
  } catch (_) {
    // Clearing a dot is never worth interrupting the user for; the next
    // refresh reconciles with the server anyway.
    return;
  }
  ref.invalidate(notificationSummaryProvider);
  ref.invalidate(notificationsProvider);
}
