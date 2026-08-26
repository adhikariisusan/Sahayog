import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';

import 'fakes.dart';

const _notification = AppNotification(
  id: '1',
  type: 'OFFER_ACCEPTED',
  title: 'Your offer was accepted',
  body: 'Your offer of 3500.00 on "Cooking" was accepted.',
  isRead: false,
);

void main() {
  testWidgets('shows an empty state when there are no notifications', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository())],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('shows real notifications returned by the API', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationRepositoryProvider.overrideWithValue(
            FakeNotificationRepository(notifications: const [_notification]),
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your offer was accepted'), findsOneWidget);
  });

  testWidgets('tapping an unread notification marks it as read', (WidgetTester tester) async {
    final fakeRepository = FakeNotificationRepository(notifications: const [_notification]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationRepositoryProvider.overrideWithValue(fakeRepository)],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Your offer was accepted'));
    await tester.pumpAndSettle();

    expect(fakeRepository.notifications.single.isRead, isTrue);
  });
}
