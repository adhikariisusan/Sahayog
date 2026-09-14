// A provider retracting their own pending offer from the "Waiting" tab of
// My Jobs — POST /jobs/{id}/bids/{bid_id}/withdraw.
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
import 'package:sahayog_mobile/presentation/provider/provider_jobs_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

const _openJob = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1000.00',
  status: 'PUBLISHED',
);

const _myOffer = Bid(id: '1', jobId: '1', providerId: '2', amount: '900.00', status: 'PENDING');

class _NoContactRepository implements ContactRepository {
  @override
  Future<String> getContact(String jobId) async => throw const AppFailure.unknown();
}

Future<void> _pumpMyJobs(
  WidgetTester tester, {
  required FakeJobRepository jobs,
  required FakeBidRepository bids,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeProviderUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        bidRepositoryProvider.overrideWithValue(bids),
        rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
        jobRepositoryProvider.overrideWithValue(jobs),
        jobLifecycleActionsProvider.overrideWithValue(FakeJobLifecycleRepository(job: _openJob)),
        contactRepositoryProvider.overrideWithValue(_NoContactRepository()),
      ],
      child: const MaterialApp(home: ProviderJobsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a live offer can be withdrawn from the Waiting tab', (tester) async {
    final jobs = FakeJobRepository(
      engagements: [
        const JobEngagement(job: _openJob, myOffer: _myOffer, stage: EngagementStage.offerSent),
      ],
    );
    final bids = FakeBidRepository();
    await _pumpMyJobs(tester, jobs: jobs, bids: bids);

    // "Waiting" is the default (first) tab.
    expect(find.text('Withdraw offer'), findsOneWidget);
    await tester.tap(find.text('Withdraw offer'));
    await tester.pumpAndSettle();

    // A confirmation dialog stands between the tap and the actual call —
    // withdrawing is not undoable from here.
    expect(bids.withdrawnBids, isEmpty);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Withdraw'));
    await tester.pumpAndSettle();

    expect(bids.withdrawnBids, ['1']);
    expect(find.text('Offer withdrawn.'), findsOneWidget);
  });

  testWidgets('declining the confirmation leaves the offer standing', (tester) async {
    final jobs = FakeJobRepository(
      engagements: [
        const JobEngagement(job: _openJob, myOffer: _myOffer, stage: EngagementStage.offerSent),
      ],
    );
    final bids = FakeBidRepository();
    await _pumpMyJobs(tester, jobs: jobs, bids: bids);

    await tester.tap(find.text('Withdraw offer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();

    expect(bids.withdrawnBids, isEmpty);
    expect(find.text('Withdraw offer'), findsOneWidget);
  });

  testWidgets('a failed withdrawal shows what actually happened', (tester) async {
    final jobs = FakeJobRepository(
      engagements: [
        const JobEngagement(job: _openJob, myOffer: _myOffer, stage: EngagementStage.offerSent),
      ],
    );
    final bids = FakeBidRepository()
      ..failure = const AppFailure(FailureKind.rejected, 'This offer is no longer live.');
    await _pumpMyJobs(tester, jobs: jobs, bids: bids);

    await tester.tap(find.text('Withdraw offer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Withdraw'));
    await tester.pumpAndSettle();

    expect(find.text('This offer is no longer live.'), findsOneWidget);
  });
}
