// The client's ability to delete, edit, and cancel their own request —
// mobile UI for backend routes that already existed with no screen calling
// them (see context/progress-tracker.md).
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
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

Finder _field(String label) => find.byKey(ValueKey(fieldKeyFor(label)));

class _NoConversation extends Conversation {
  const _NoConversation() : super(id: 'none', jobId: 'none', clientId: '1', providerId: '2');
}

const _draftJob = Job(
  id: '1',
  title: 'Fix leaking tap',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1500.00',
  status: 'DRAFT',
);

const _openJob = Job(
  id: '2',
  title: 'Fix leaking tap',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1500.00',
  status: 'PUBLISHED',
);

const _hiredJob = Job(
  id: '3',
  title: 'Fix leaking tap',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1500.00',
  agreedAmount: '1500.00',
  status: 'ACCEPTED',
);

Future<void> _pump(WidgetTester tester, {required FakeJobRepository jobs, required Job job}) async {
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
        jobRepositoryProvider.overrideWithValue(jobs),
      ],
      child: MaterialApp(home: RequestDetailsScreen(job: job)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert_rounded));
  await tester.pumpAndSettle();
}

void main() {
  group('deleting a request', () {
    testWidgets('a draft offers Delete, and deleting it pops back', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_draftJob]);
      await _pump(tester, jobs: jobs, job: _draftJob);

      await _openMenu(tester);
      expect(find.text('Delete request'), findsOneWidget);
      expect(find.text('Edit request'), findsOneWidget);
      expect(find.text('Cancel request'), findsOneWidget);

      await tester.tap(find.text('Delete request'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(jobs.deletedJobIds, ['1']);
    });

    testWidgets('a published job offers no Delete', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_openJob]);
      await _pump(tester, jobs: jobs, job: _openJob);

      await _openMenu(tester);
      expect(find.text('Delete request'), findsNothing);
      expect(find.text('Edit request'), findsOneWidget);
      expect(find.text('Cancel request'), findsOneWidget);
    });
  });

  group('editing a request', () {
    testWidgets('opens the edit screen pre-filled, and saves the changes', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_openJob]);
      await _pump(tester, jobs: jobs, job: _openJob);

      await _openMenu(tester);
      await tester.tap(find.text('Edit request'));
      await tester.pumpAndSettle();

      expect(find.text('Edit request'), findsOneWidget);
      expect(_field('What you need'), findsOneWidget);

      await tester.enterText(_field('How much will you pay for this job?'), '2000');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(jobs.editedJobIds, ['2']);
    });

    testWidgets('a hired job offers no Edit', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_hiredJob]);
      await _pump(tester, jobs: jobs, job: _hiredJob);

      await _openMenu(tester);
      expect(find.text('Edit request'), findsNothing);
      expect(find.text('Delete request'), findsNothing);
      expect(find.text('Cancel request'), findsOneWidget);
    });
  });

  group('cancelling a request', () {
    testWidgets('before a provider is hired, a reason is optional', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_openJob]);
      await _pump(tester, jobs: jobs, job: _openJob);

      await _openMenu(tester);
      await tester.tap(find.text('Cancel request'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel request'));
      await tester.pumpAndSettle();

      expect(jobs.cancelledJobs, [(jobId: '2', reason: null)]);
      expect(find.text('Request cancelled.'), findsOneWidget);
    });

    testWidgets('once a provider is hired, a reason is required', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_hiredJob]);
      await _pump(tester, jobs: jobs, job: _hiredJob);

      await _openMenu(tester);
      await tester.tap(find.text('Cancel request'));
      await tester.pumpAndSettle();

      // Submitting blank fails validation — nothing is sent yet.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel request'));
      await tester.pumpAndSettle();
      expect(jobs.cancelledJobs, isEmpty);
      expect(find.text('A reason is required'), findsOneWidget);

      await tester.enterText(_field('Reason (required)'), 'Found someone else already.');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel request'));
      await tester.pumpAndSettle();

      expect(jobs.cancelledJobs, [(jobId: '3', reason: 'Found someone else already.')]);
    });

    testWidgets('a failed cancel shows what actually happened', (tester) async {
      final jobs = FakeJobRepository(myJobs: const [_openJob])
        ..failure = const AppFailure(FailureKind.rejected, 'This request already moved on.');
      await _pump(tester, jobs: jobs, job: _openJob);

      await _openMenu(tester);
      await tester.tap(find.text('Cancel request'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel request'));
      await tester.pumpAndSettle();

      expect(find.text('This request already moved on.'), findsOneWidget);
    });
  });
}
