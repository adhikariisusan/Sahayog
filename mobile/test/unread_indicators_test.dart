// Red dots have to mean something: they come from the server's per-account
// unread state, they clear when the user genuinely looks, and they never
// carry over from the account signed in before.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/notification_summary.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_unread_dot.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/requests/my_requests_screen.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

const _job = Job(
  id: '7',
  title: 'Fix leaking tap',
  description: 'Kitchen',
  categoryId: '1',
  offeredAmount: '1500.00',
  status: 'BIDS_RECEIVED',
  openOfferCount: 1,
);

const _summaryWithOneJobUpdate = NotificationSummary(
  unreadTotal: 1,
  unreadMessages: 0,
  unreadByJob: {'7': 1},
);

/// Wraps [child] in a scope where everything comes from fakes, so the only
/// source of unread state is [notifications].
Widget _scoped(FakeNotificationRepository notifications, Widget child) {
  return ProviderScope(
    overrides: [
      userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
      categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
      providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
      rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
      notificationRepositoryProvider.overrideWithValue(notifications),
      bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
      jobAttachmentRepositoryProvider.overrideWithValue(FakeJobAttachmentRepository()),
      chatRepositoryProvider.overrideWithValue(
        FakeChatRepository(conversation: const _NoConversation()),
      ),
      jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  testWidgets('a job with unseen updates carries a badge in the request list', (tester) async {
    final notifications = FakeNotificationRepository(summary: _summaryWithOneJobUpdate);

    await tester.pumpWidget(_scoped(notifications, const MyRequestsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('1 new update'), findsOneWidget);
  });

  testWidgets('no badge appears when the server says there is nothing unseen', (tester) async {
    final notifications = FakeNotificationRepository();

    await tester.pumpWidget(_scoped(notifications, const MyRequestsScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(SahayogUnreadBadge), findsOneWidget);
    expect(find.textContaining('new update'), findsNothing);
  });

  testWidgets('opening a request clears its dot server-side, not just on screen', (tester) async {
    final notifications = FakeNotificationRepository(summary: _summaryWithOneJobUpdate);

    await tester.pumpWidget(_scoped(notifications, const RequestDetailsScreen(job: _job)));
    await tester.pumpAndSettle();

    // The dot is gone because the server was told it was read — which is
    // what makes it stay gone after a restart.
    expect(notifications.markedJobsRead, ['7']);
    expect(notifications.summary.unreadTotal, 0);
  });

  testWidgets('a rebuild neither invents nor erases a dot', (tester) async {
    final notifications = FakeNotificationRepository(summary: _summaryWithOneJobUpdate);

    await tester.pumpWidget(_scoped(notifications, const MyRequestsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('1 new update'), findsOneWidget);

    // Force a rebuild without any state change.
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('1 new update'), findsOneWidget);
  });

  testWidgets('signing out drops the previous account\'s unread state', (tester) async {
    // The leak this guards: these are plain, non-autoDispose providers, so
    // without a reset the next account inherits this one's dots.
    final notifications = FakeNotificationRepository(summary: _summaryWithOneJobUpdate);
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      _scoped(
        notifications,
        Consumer(
          builder: (context, ref, child) {
            capturedRef = ref;
            final summary =
                ref.watch(notificationSummaryProvider).value ?? NotificationSummary.empty;
            return Scaffold(body: Center(child: Text('unread ${summary.unreadTotal}')));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('unread 1'), findsOneWidget);

    // The "next account" has nothing unread.
    notifications.summary = NotificationSummary.empty;
    resetSessionScopedProviders(capturedRef.container);
    await tester.pumpAndSettle();

    expect(find.text('unread 0'), findsOneWidget);
  });
}

class _NoConversation extends Conversation {
  const _NoConversation() : super(id: 'none', jobId: 'none', clientId: '1', providerId: '2');
}
