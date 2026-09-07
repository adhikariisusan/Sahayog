import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final hasUnread = notificationsAsync.maybeWhen(
      data: (notifications) => notifications.any((n) => !n.isRead),
      orElse: () => false,
    );

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(
              title: 'Updates',
              subtitle: 'What has changed on your jobs',
              actions: [
                if (hasUnread)
                  TextButton(
                    onPressed: () async {
                      // Clearing everything at once is a real server-side
                      // change, so both the list and every dot in the app
                      // are re-read from it afterwards.
                      await ref.read(notificationRepositoryProvider).markAllRead();
                      ref.invalidate(notificationsProvider);
                      ref.invalidate(notificationSummaryProvider);
                    },
                    child: const Text('Mark all read', style: TextStyle(fontSize: 12.5)),
                  ),
              ],
            ),
            Expanded(
              child: notificationsAsync.when(
                data: (notifications) {
                  if (notifications.isEmpty) {
                    return const SahayogEmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'Nothing new',
                      message: 'Offers, acceptances, work updates and payments show up here.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(notificationsProvider);
                      ref.invalidate(notificationSummaryProvider);
                    },
                    child: ListView.separated(
                      padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                      itemCount: notifications.length,
                      separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) =>
                          RepaintBoundary(child: _NotificationCard(notification: notifications[index])),
                    ),
                  );
                },
                loading: () => const SahayogListSkeleton(itemCount: 4),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load notifications.',
                  onRetry: () => ref.invalidate(notificationsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends ConsumerWidget {
  const _NotificationCard({required this.notification});

  final AppNotification notification;

  /// Maps the backend's notification type to an icon and an accent colour,
  /// so a "coins earned" update reads differently at a glance from a
  /// "job completed" one.
  (IconData, Color) _visual(BuildContext context) {
    switch (notification.type) {
      case 'OFFER_RECEIVED':
        return (Icons.local_offer_outlined, context.colors.primary);
      case 'COUNTER_OFFER_RECEIVED':
        // Amber: this is a decision waiting on the client, not good news.
        return (Icons.published_with_changes_rounded, context.colors.warning);
      case 'OFFER_ACCEPTED':
      case 'JOB_ACCEPTED':
        return (Icons.handshake_outlined, context.colors.success);
      case 'OFFER_REJECTED':
        return (Icons.do_not_disturb_alt_rounded, context.colors.error);
      case 'JOB_STARTED':
        return (Icons.play_circle_outline_rounded, context.colors.primary);
      case 'JOB_COMPLETED':
        // The work is done but money hasn't moved, so this is not "success".
        return (Icons.task_alt_rounded, context.colors.warning);
      case 'PAYMENT_CONFIRMED':
        return (Icons.verified_outlined, context.colors.success);
      case 'COINS_EARNED':
        return (Icons.monetization_on_outlined, context.colors.coin);
      case 'MESSAGE_RECEIVED':
        return (Icons.chat_bubble_outline_rounded, context.colors.primary);
      default:
        return (Icons.notifications_none_rounded, context.colors.textMuted);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (icon, color) = _visual(context);
    final isUnread = !notification.isRead;

    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      // Unread items get a faint tinted ground and a dot, so the list is
      // scannable without shouting.
      color: isUnread ? context.colors.primarySoft : context.colors.surface,
      onTap: isUnread
          ? () async {
              await ref.read(notificationRepositoryProvider).markAsRead(notification.id);
              ref.invalidate(notificationsProvider);
              // The dots elsewhere in the app read the same server state, so
              // they have to be re-read too — otherwise this one disappears
              // here and lingers on the nav bar.
              ref.invalidate(notificationSummaryProvider);
            }
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: AppRadius.mdAll),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(notification.body, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (isUnread) ...[
            const SizedBox(width: AppSpacing.sm),
            Container(
              margin: const EdgeInsets.only(top: 6),
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
            ),
          ],
        ],
      ),
    );
  }
}
