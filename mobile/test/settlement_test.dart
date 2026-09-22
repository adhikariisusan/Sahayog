// The client's half of the Dual-Handshake settlement on the request-details
// screen: confirming "Job done, I've paid" and raising a dispute — mobile UI
// for backend routes that already existed with no screen calling them (see
// context/progress-tracker.md).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

class _NoConversation extends Conversation {
  const _NoConversation() : super(id: 'none', jobId: 'none', clientId: '1', providerId: '2');
}

const _completedJob = Job(
  id: '1',
  title: 'Fix leaking tap',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1500.00',
  agreedAmount: '1500.00',
  status: 'COMPLETED',
);

const _closedJob = Job(
  id: '3',
  title: 'Fix leaking tap',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1500.00',
  agreedAmount: '1500.00',
  status: 'CLOSED',
  jobDoneConfirmed: true,
  paymentReceivedConfirmed: true,
);

const _disputedJob = Job(
  id: '2',
  title: 'Fix leaking tap',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1500.00',
  agreedAmount: '1500.00',
  status: 'DISPUTED',
);

Future<void> _pump(
  WidgetTester tester, {
  required FakeJobLifecycleRepository lifecycle,
  required Job job,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
        rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
        jobAttachmentRepositoryProvider.overrideWithValue(FakeJobAttachmentRepository()),
        chatRepositoryProvider.overrideWithValue(
          FakeChatRepository(conversation: const _NoConversation()),
        ),
        jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: [job])),
        jobLifecycleActionsProvider.overrideWithValue(lifecycle),
      ],
      child: MaterialApp(home: RequestDetailsScreen(job: job)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('confirming the job is done', () {
    testWidgets('is a bare one-tap — no confirmation dialog', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(job: _completedJob);
      await _pump(tester, lifecycle: lifecycle, job: _completedJob);

      expect(find.text("Job done, I've paid"), findsOneWidget);
      await tester.tap(find.text("Job done, I've paid"));
      await tester.pumpAndSettle();

      expect(lifecycle.jobDoneConfirmations, 1);
      expect(lifecycle.job.jobDoneConfirmed, isTrue);
      // Still waiting on the provider — this alone does not close it.
      expect(lifecycle.job.status, 'COMPLETED');
    });

    testWidgets('closes the job once the provider had already confirmed', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(
        job: const Job(
          id: '1',
          title: 'Fix leaking tap',
          description: 'Kitchen tap',
          categoryId: '1',
          offeredAmount: '1500.00',
          agreedAmount: '1500.00',
          status: 'COMPLETED',
          paymentReceivedConfirmed: true,
        ),
      );
      await _pump(tester, lifecycle: lifecycle, job: lifecycle.job);

      await tester.tap(find.text("Job done, I've paid"));
      await tester.pumpAndSettle();

      expect(lifecycle.job.status, 'CLOSED');
    });

    testWidgets('a failed confirmation shows what actually happened', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(job: _completedJob)
        ..failure = const AppFailure(FailureKind.rejected, 'This job is no longer awaiting settlement.');
      await _pump(tester, lifecycle: lifecycle, job: _completedJob);

      await tester.tap(find.text("Job done, I've paid"));
      await tester.pumpAndSettle();

      expect(find.text('This job is no longer awaiting settlement.'), findsOneWidget);
    });
  });

  group('raising a dispute', () {
    testWidgets('is available once the work is finished, behind a confirmation', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(job: _completedJob);
      await _pump(tester, lifecycle: lifecycle, job: _completedJob);

      await tester.tap(find.text('Raise a dispute'));
      await tester.pumpAndSettle();
      expect(lifecycle.disputesRaised, 0);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Raise dispute'));
      await tester.pumpAndSettle();

      expect(lifecycle.disputesRaised, 1);
      expect(lifecycle.job.status, 'DISPUTED');
    });

    testWidgets('a disputed job shows review copy and no settlement actions', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(job: _disputedJob);
      await _pump(tester, lifecycle: lifecycle, job: _disputedJob);

      expect(find.textContaining('under review'), findsOneWidget);
      expect(find.text("Job done, I've paid"), findsNothing);
      expect(find.text('Raise a dispute'), findsNothing);
    });
  });

  group('rating the provider', () {
    testWidgets('tapping a star submits that rating immediately', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(job: _closedJob);
      await _pump(tester, lifecycle: lifecycle, job: _closedJob);

      expect(find.text('Rate the provider'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.star_border_rounded).at(4));
      await tester.pumpAndSettle();

      expect(lifecycle.ratingsSubmitted, 1);
      expect(lifecycle.job.ratingStars, 5);
    });

    testWidgets('an already-rated job shows what was given, not the picker', (tester) async {
      final lifecycle = FakeJobLifecycleRepository(
        job: const Job(
          id: '3',
          title: 'Fix leaking tap',
          description: 'Kitchen tap',
          categoryId: '1',
          offeredAmount: '1500.00',
          agreedAmount: '1500.00',
          status: 'CLOSED',
          jobDoneConfirmed: true,
          paymentReceivedConfirmed: true,
          ratingStars: 4,
        ),
      );
      await _pump(tester, lifecycle: lifecycle, job: lifecycle.job);

      expect(find.text('You rated this provider'), findsOneWidget);
      // 4 of 5 stars filled, matching the rating given — tapping any of
      // them (filled or not) must not resubmit, since it's already rated.
      await tester.tap(find.byIcon(Icons.star_rounded).first);
      await tester.pumpAndSettle();
      expect(lifecycle.ratingsSubmitted, 0);
    });
  });
}
