import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: notificationsAsync.when(
          data: (notifications) {
            if (notifications.isEmpty) {
              return const SahayogEmptyState(
                icon: Icons.notifications_none,
                title: 'No notifications yet',
                message: 'Updates about your requests and offers will appear here.',
              );
            }
            return ListView.separated(
              padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 12),
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
              itemBuilder: (context, index) => _NotificationTile(notification: notifications[index]),
            );
          },
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load notifications.',
            onRetry: () => ref.invalidate(notificationsProvider),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.notification});

  final AppNotification notification;

  IconData get _icon {
    switch (notification.type) {
      case 'OFFER_RECEIVED':
        return Icons.local_offer_outlined;
      case 'OFFER_ACCEPTED':
        return Icons.handshake_outlined;
      case 'JOB_STARTED':
        return Icons.play_circle_outline;
      case 'JOB_COMPLETED':
        return Icons.check_circle_outline;
      case 'COINS_EARNED':
        return Icons.monetization_on_outlined;
      case 'MESSAGE_RECEIVED':
        return Icons.chat_bubble_outline;
      default:
        return Icons.notifications_none;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: notification.isRead ? AppColors.fieldFill : AppColors.surfaceTint,
        child: Icon(_icon, color: AppColors.accentBlue),
      ),
      title: Text(
        notification.title,
        style: TextStyle(fontWeight: notification.isRead ? FontWeight.w500 : FontWeight.w700),
      ),
      subtitle: Text(notification.body, style: const TextStyle(fontSize: 12.5)),
      trailing: notification.isRead
          ? null
          : const Icon(Icons.circle, size: 8, color: AppColors.accentBlue),
      onTap: notification.isRead
          ? null
          : () async {
              await ref.read(notificationRepositoryProvider).markAsRead(notification.id);
              ref.invalidate(notificationsProvider);
            },
    );
  }
}
