// The provider job feed pages as the list is scrolled: more jobs load near
// the bottom, duplicate requests/jobs are prevented, and loading/error/
// end-of-list states all show something sensible.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

List<Job> _jobs(int count) => [
  for (var i = 0; i < count; i++)
    Job(
      id: 'job-$i',
      title: 'Job $i',
      description: 'd',
      categoryId: '1',
      offeredAmount: '100.00',
      status: 'PUBLISHED',
    ),
];

Future<FakeJobRepository> _pumpFeed(WidgetTester tester, {required List<Job> feed}) async {
  final jobs = FakeJobRepository(feed: feed);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeProviderUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
        jobRepositoryProvider.overrideWithValue(jobs),
        bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
      ],
      child: const MaterialApp(home: ProviderHomeScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return jobs;
}

/// Scrolls the feed's ListView to its very bottom, which is what triggers
/// `_JobsFeed`'s near-bottom load-more check.
Future<void> _scrollToBottom(WidgetTester tester) async {
  await tester.drag(find.byType(ListView).first, const Offset(0, -100000));
  await tester.pump();
}

void main() {
  group('job feed pagination', () {
    testWidgets('the first page requests the page size, not the whole feed', (tester) async {
      final jobs = await _pumpFeed(tester, feed: _jobs(feedPageSize));

      expect(jobs.feedRequests, hasLength(1));
      expect(jobs.feedRequests.single.limit, feedPageSize);
      expect(jobs.feedRequests.single.offset, 0);
    });

    testWidgets('scrolling near the bottom loads the next page and appends it', (tester) async {
      final jobs = await _pumpFeed(tester, feed: _jobs(feedPageSize + 5));

      expect(find.text('Job 0'), findsOneWidget);
      expect(find.text('Job ${feedPageSize + 4}'), findsNothing);

      await _scrollToBottom(tester);
      await tester.pumpAndSettle();

      expect(jobs.feedRequests, hasLength(2));
      expect(jobs.feedRequests.last.limit, feedPageSize);
      expect(jobs.feedRequests.last.offset, feedPageSize);
      expect(find.text('Job ${feedPageSize + 4}'), findsOneWidget);
    });

    testWidgets('a page shorter than the page size ends the list — no further requests', (
      tester,
    ) async {
      // Exactly one page's worth: the very first fetch is already the last
      // page, so scrolling to the bottom must not fire a second request.
      final jobs = await _pumpFeed(tester, feed: _jobs(feedPageSize - 1));

      await _scrollToBottom(tester);
      await tester.pumpAndSettle();
      await _scrollToBottom(tester);
      await tester.pumpAndSettle();

      expect(jobs.feedRequests, hasLength(1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
      'a page still loading stays loading — no spurious extra request while it is in flight',
      (tester) async {
        // feedPageSize + 10, not an exact multiple of feedPageSize: once the
        // second (short) page arrives, `_hasMore` correctly goes false, so
        // there is nothing left to legitimately request afterwards — any
        // further request recorded here would be a genuine duplicate.
        final jobs = await _pumpFeed(tester, feed: _jobs(feedPageSize + 10));

        // Gate the load-more call so it stays in flight, then let several
        // more frames pass — the `_isLoadingMore` guard must keep holding
        // for as long as that request is outstanding, not just on the frame
        // it started.
        jobs.loadGate = Completer<void>();
        await _scrollToBottom(tester);
        await tester.pump();
        expect(jobs.feedRequests, hasLength(2)); // page 1 + exactly one load-more attempt

        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(jobs.feedRequests, hasLength(2)); // still just the one — no duplicate fired

        jobs.loadGate!.complete();
        await tester.pumpAndSettle();

        expect(jobs.feedRequests, hasLength(2));
      },
    );

    testWidgets('loading a page that overlaps the base page does not duplicate jobs', (tester) async {
      // A defensive guard: even if a page fetch returned a job the base page
      // already had, the feed must not render it twice. The duplicate is
      // placed right at the page boundary (the last item of page 1) so that,
      // if the guard failed, both copies would land next to each other and
      // both be visible after scrolling to the bottom.
      final page1 = _jobs(feedPageSize);
      final newJob = Job(
        id: 'job-$feedPageSize',
        title: 'Job $feedPageSize',
        description: 'd',
        categoryId: '1',
        offeredAmount: '100.00',
        status: 'PUBLISHED',
      );
      final jobs = FakeJobRepository()
        ..scriptedPages = [
          page1,
          [page1.last, newJob], // page1.last repeated — the overlap
        ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeProviderUser)),
            categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
            providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
            notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
            rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
            jobRepositoryProvider.overrideWithValue(jobs),
            bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
          ],
          child: const MaterialApp(home: ProviderHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollToBottom(tester);
      await tester.pumpAndSettle();

      expect(find.text(page1.last.title), findsOneWidget);
      expect(find.text('Job $feedPageSize'), findsOneWidget);
    });

    testWidgets('a load-more failure shows an inline retry that succeeds on tap', (tester) async {
      final jobs = await _pumpFeed(tester, feed: _jobs(feedPageSize + 5));

      jobs.failure = const AppFailure(FailureKind.offline, 'No connection.');
      await _scrollToBottom(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('retry'), findsOneWidget);
      expect(find.text('Job ${feedPageSize + 4}'), findsNothing);

      jobs.failure = null;
      await tester.tap(find.textContaining('retry'));
      await tester.pumpAndSettle();
      await _scrollToBottom(tester);
      await tester.pumpAndSettle();

      expect(find.text('Job ${feedPageSize + 4}'), findsOneWidget);
      expect(find.textContaining('retry'), findsNothing);
    });

    testWidgets('pulling to refresh resets to page one, discarding loaded extra pages', (
      tester,
    ) async {
      final jobs = await _pumpFeed(tester, feed: _jobs(feedPageSize + 5));
      await _scrollToBottom(tester);
      await tester.pumpAndSettle();
      expect(find.text('Job ${feedPageSize + 4}'), findsOneWidget);

      // Back to the top first — pull-to-refresh only activates on overscroll
      // at the very top of the list.
      await tester.drag(find.byType(ListView).first, const Offset(0, 100000));
      await tester.pump();
      await tester.fling(find.byType(ListView).first, const Offset(0, 300), 1000);
      await tester.pumpAndSettle();

      // Back to just page one — the extra page loaded before refresh is gone
      // until scrolled to again.
      expect(find.text('Job 0'), findsOneWidget);
      expect(find.text('Job ${feedPageSize + 4}'), findsNothing);
      expect(jobs.feedRequests.last.offset, 0);
    });
  });
}
