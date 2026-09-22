// The provider's side of a job, end to end: hired -> working -> work
// finished -> payment confirmed -> closed.
//
// The rule this exists to hold: marking the work finished must NOT end the
// job. The provider still has to be paid, and only their confirmation of
// that closes it — for both sides.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/domain/repositories/contact_repository.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/contact_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_map_card.dart';
import 'package:sahayog_mobile/presentation/provider/provider_jobs_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

const _hiredJob = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1000.00',
  agreedAmount: '1000.00',
  status: 'ACCEPTED',
);

const _myOffer = Bid(id: '1', jobId: '1', providerId: '2', amount: '1000.00', status: 'ACCEPTED');

const _hiredJobWithLocation = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1000.00',
  agreedAmount: '1000.00',
  status: 'ACCEPTED',
  latitude: 27.7172,
  longitude: 85.3240,
  address: 'Baneshwor, Kathmandu',
);

/// Rebuilds the engagement list from the lifecycle fake's current job, the
/// way the server would after each action.
class _EngagementJobRepository extends FakeJobRepository {
  _EngagementJobRepository(this.lifecycle);

  final FakeJobLifecycleRepository lifecycle;

  static EngagementStage _stageFor(String status) {
    switch (status) {
      case 'IN_PROGRESS':
        return EngagementStage.working;
      case 'COMPLETED':
        return EngagementStage.awaitingPayment;
      case 'DISPUTED':
        return EngagementStage.disputed;
      case 'CLOSED':
        return EngagementStage.closed;
      default:
        return EngagementStage.hired;
    }
  }

  @override
  Future<List<JobEngagement>> getMyEngagements() async => [
        JobEngagement(
          job: lifecycle.job,
          myOffer: _myOffer,
          stage: _stageFor(lifecycle.job.status),
        ),
      ];

  @override
  Future<Job> getJob(String jobId) async => lifecycle.job;
}

Future<void> _pumpMyJobs(WidgetTester tester, FakeJobLifecycleRepository lifecycle) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeProviderUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
        rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
        jobRepositoryProvider.overrideWithValue(_EngagementJobRepository(lifecycle)),
        jobLifecycleActionsProvider.overrideWithValue(lifecycle),
        contactRepositoryProvider.overrideWithValue(
          _FakeContactRepository(phoneNumber: '+9779812345678'),
        ),
      ],
      child: const MaterialApp(home: ProviderJobsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

/// Confirms a dialog by tapping its filled action.
Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a job runs from hired to closed, and only payment closes it', (tester) async {
    // The client's "Job Done" confirmation is simulated as already in, so
    // this scenario — provider-only — still reaches a real CLOSED. The
    // two-sided wait itself (provider confirms, client hasn't) is its own
    // test below.
    final lifecycle = FakeJobLifecycleRepository(job: _hiredJob, clientAlreadyConfirmed: true);
    await _pumpMyJobs(tester, lifecycle);

    // "My work" is the second group, and a hired job belongs there.
    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    expect(find.text('Start work'), findsOneWidget);
    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();

    expect(find.text('Work is finished'), findsOneWidget);
    await tester.tap(find.text('Work is finished'));
    await tester.pumpAndSettle();
    await _confirm(tester, "Yes, it's finished");

    // The job has NOT closed: it is still in "My work", now asking to be
    // paid. This is the whole point — finishing the work is not the end.
    expect(lifecycle.job.status, 'COMPLETED');
    expect(find.text('Payment received'), findsOneWidget);
    expect(find.text('Waiting to be paid'), findsOneWidget);
    expect(lifecycle.paymentConfirmations, 0);

    await tester.tap(find.text('Payment received'));
    await tester.pumpAndSettle();
    await _confirm(tester, 'Yes, I was paid');

    expect(lifecycle.job.status, 'CLOSED');
    expect(lifecycle.payment, isNotNull);

    // And it has moved into Finished.
    await tester.tap(find.text('Finished'));
    await tester.pumpAndSettle();
    expect(find.text('Paid and closed.'), findsOneWidget);
  });

  testWidgets("a hired job shows the client's pinned location on a map", (tester) async {
    // Previously the map only ever rendered on the pre-hire browsing
    // screen (ProviderJobDetailScreen) — once a provider was actually
    // hired, "My Jobs" never showed where the job was at all.
    final lifecycle = FakeJobLifecycleRepository(job: _hiredJobWithLocation);
    await _pumpMyJobs(tester, lifecycle);

    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    expect(find.byType(SahayogMapCard), findsOneWidget);
  });

  testWidgets('the client contact only appears once the work is finished', (tester) async {
    final lifecycle = FakeJobLifecycleRepository(job: _hiredJob);
    await _pumpMyJobs(tester, lifecycle);
    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    expect(find.text('+9779812345678'), findsNothing);

    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work is finished'));
    await tester.pumpAndSettle();
    await _confirm(tester, "Yes, it's finished");

    expect(find.text('+9779812345678'), findsOneWidget);
  });

  testWidgets('tapping Payment received twice still records one payment', (tester) async {
    // A jammed button must not become two payments. The backend guarantees
    // this with one payment row per job; this asserts the app surfaces that
    // rather than fighting it with local flags.
    final lifecycle = FakeJobLifecycleRepository(
      job: Job(
        id: _hiredJob.id,
        title: _hiredJob.title,
        description: _hiredJob.description,
        categoryId: _hiredJob.categoryId,
        offeredAmount: _hiredJob.offeredAmount,
        agreedAmount: _hiredJob.agreedAmount,
        status: 'COMPLETED',
        jobDoneConfirmed: true,
      ),
    );
    await _pumpMyJobs(tester, lifecycle);
    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Payment received'));
    await tester.pumpAndSettle();
    await _confirm(tester, 'Yes, I was paid');

    expect(lifecycle.paymentConfirmations, 1);
    expect(lifecycle.job.status, 'CLOSED');

    // A second attempt from a stale screen resolves to the same payment.
    await lifecycle.confirmPaymentReceived(lifecycle.job.id);
    expect(lifecycle.payment!.id, 'pay-1');
  });

  testWidgets('confirming payment alone does not close the job — it waits on the client', (
    tester,
  ) async {
    final lifecycle = FakeJobLifecycleRepository(job: _hiredJob);
    await _pumpMyJobs(tester, lifecycle);
    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work is finished'));
    await tester.pumpAndSettle();
    await _confirm(tester, "Yes, it's finished");
    // Let the first snackbar's own timer clear so the second one asserted
    // below isn't queued behind it.
    await tester.pump(const Duration(seconds: 5));

    await tester.tap(find.text('Payment received'));
    await tester.pumpAndSettle();
    await _confirm(tester, 'Yes, I was paid');

    // This side is done, but the client hasn't confirmed — the job stays
    // COMPLETED, and the button is gone rather than inviting a re-tap. (The
    // transient snackbar confirming this isn't asserted here — the queued
    // provider refetch that follows keeps pumpAndSettle running long enough
    // for the snackbar's own timer to also clear it, so the durable copy
    // below is what a test can reliably observe.)
    expect(lifecycle.job.status, 'COMPLETED');
    expect(lifecycle.job.paymentReceivedConfirmed, isTrue);
    expect(find.text('Payment received'), findsNothing);
    expect(find.text('You confirmed payment. Waiting for the client to confirm too.'), findsOneWidget);
  });

  testWidgets('a dispute can be raised once the work is finished', (tester) async {
    final lifecycle = FakeJobLifecycleRepository(job: _hiredJob);
    await _pumpMyJobs(tester, lifecycle);
    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work is finished'));
    await tester.pumpAndSettle();
    await _confirm(tester, "Yes, it's finished");
    await tester.pump(const Duration(seconds: 5));

    expect(find.text('Raise a dispute'), findsOneWidget);
    await tester.tap(find.text('Raise a dispute'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Raise dispute'));
    await tester.pumpAndSettle();

    expect(lifecycle.disputesRaised, 1);
    expect(lifecycle.job.status, 'DISPUTED');
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('Under review — an admin will decide how this settles.'), findsOneWidget);
  });

  testWidgets('a failed lifecycle action shows what actually happened, not a fixed guess', (
    tester,
  ) async {
    final lifecycle = FakeJobLifecycleRepository(job: _hiredJob)
      ..failure = const AppFailure(FailureKind.rejected, 'This job is no longer yours to start.');
    await _pumpMyJobs(tester, lifecycle);
    await tester.tap(find.text('My work'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();

    expect(find.text('This job is no longer yours to start.'), findsOneWidget);
    expect(
      find.text("That didn't go through. We've refreshed this job — please check it."),
      findsNothing,
    );
  });
}

class _FakeContactRepository implements ContactRepository {
  _FakeContactRepository({required this.phoneNumber});

  final String phoneNumber;

  @override
  Future<String> getContact(String jobId) async => phoneNumber;
}
