// The counter-offer flow: a price with a reason, no accidental acceptance,
// and no duplicate offers from a jammed button.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_job_detail_screen.dart';
import 'package:sahayog_mobile/presentation/requests/request_details_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';

import 'fakes.dart';

/// Fields carry their label as a key, since the visible label is a sibling
/// above the input rather than a child of it.
Finder _field(String label) => find.byKey(ValueKey(fieldKeyFor(label)));

const _openJob = Job(
  id: '1',
  title: 'Fix leaking tap',
  description: 'Kitchen',
  categoryId: '1',
  offeredAmount: '1500.00',
  status: 'PUBLISHED',
);

Future<void> _pumpFeed(WidgetTester tester, FakeBidRepository bids) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeProviderUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
        jobRepositoryProvider.overrideWithValue(FakeJobRepository(feed: const [_openJob])),
        bidRepositoryProvider.overrideWithValue(bids),
      ],
      child: const MaterialApp(home: ProviderHomeScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSuggestSheet(WidgetTester tester) async {
  await tester.tap(find.text('Suggest price'));
  await tester.pumpAndSettle();
}

void main() {
  group('sending a counter-offer', () {
    testWidgets('sends the price and the reason together', (tester) async {
      final bids = FakeBidRepository();
      await _pumpFeed(tester, bids);
      await _openSuggestSheet(tester);

      await tester.enterText(_field('Your price (Rs.)'), '2000');
      await tester.enterText(
        _field('Why this price?'),
        'Extra plumbing work is required.',
      );
      await tester.tap(find.text('Send to client'));
      await tester.pumpAndSettle();

      expect(bids.submitted, hasLength(1));
      expect(bids.submitted.single.amount, '2000');
      expect(bids.submitted.single.note, 'Extra plumbing work is required.');
    });

    testWidgets('the sheet says plainly that nothing is agreed yet', (tester) async {
      // The bug this guards is a provider believing a counter-offer took the
      // job — and a client then seeing an acceptance they never made.
      await _pumpFeed(tester, FakeBidRepository());
      await _openSuggestSheet(tester);

      expect(
        find.textContaining('The job is not yours until they accept.'),
        findsOneWidget,
      );
    });

    testWidgets('a reason is optional, so a price alone still goes through', (tester) async {
      final bids = FakeBidRepository();
      await _pumpFeed(tester, bids);
      await _openSuggestSheet(tester);

      await tester.enterText(_field('Your price (Rs.)'), '2000');
      await tester.tap(find.text('Send to client'));
      await tester.pumpAndSettle();

      expect(bids.submitted.single.note, isNull);
    });

    testWidgets('an empty or zero price is refused before any request is made', (tester) async {
      final bids = FakeBidRepository();
      await _pumpFeed(tester, bids);
      await _openSuggestSheet(tester);

      await tester.enterText(_field('Your price (Rs.)'), '0');
      await tester.tap(find.text('Send to client'));
      await tester.pumpAndSettle();

      expect(bids.submitted, isEmpty);
      expect(find.text('Enter a valid amount greater than 0'), findsOneWidget);
    });
  });

  group('taking a job', () {
    testWidgets('needs an explicit confirmation that names the price', (tester) async {
      final bids = FakeBidRepository();
      await _pumpFeed(tester, bids);

      await tester.tap(find.text('Take this job'));
      await tester.pumpAndSettle();

      expect(find.textContaining('You will be hired for Rs. 1500.00'), findsOneWidget);
      expect(bids.acceptedOffers, isEmpty);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(bids.acceptedOffers, isEmpty);
    });

    testWidgets('a job taken by someone else fails honestly instead of looking accepted', (tester) async {
      // Shaped the way the backend's real 409 conflict actually arrives —
      // FailureKind.rejected with the server's own detail message — not a
      // generic failure. The message shown must come from the failure
      // itself, not be assumed.
      final bids = FakeBidRepository()
        ..failure = const AppFailure(FailureKind.rejected, 'This job has already been taken');
      await _pumpFeed(tester, bids);

      await tester.tap(find.text('Take this job'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, take it'));
      await tester.pumpAndSettle();

      expect(find.text('This job has already been taken'), findsOneWidget);
    });

    testWidgets('an unrelated failure is shown honestly, not blamed on someone else taking it', (tester) async {
      // The bug this guards: every failure used to be shown as "someone
      // else took it," even a network blip or a server error that had
      // nothing to do with the job actually being taken.
      final bids = FakeBidRepository()..failure = const AppFailure.unknown();
      await _pumpFeed(tester, bids);

      await tester.tap(find.text('Take this job'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, take it'));
      await tester.pumpAndSettle();

      expect(
        find.text('This job is no longer available — someone else took it.'),
        findsNothing,
      );
      expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    });
  });

  group('the client responding', () {
    Future<void> pumpDetails(WidgetTester tester, FakeBidRepository bids, {List<Bid> offers = const []}) async {
      bids.jobBids = offers;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
            categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
            notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
            jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_openJob])),
            bidRepositoryProvider.overrideWithValue(bids),
            jobAttachmentRepositoryProvider.overrideWithValue(FakeJobAttachmentRepository()),
            chatRepositoryProvider.overrideWithValue(
              FakeChatRepository(
                conversation: const _NoConversation(),
              ),
            ),
          ],
          child: const MaterialApp(home: RequestDetailsScreen(job: _openJob)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets("shows the provider's price, their reason, and what they were asked", (tester) async {
      final bids = FakeBidRepository();
      await pumpDetails(
        tester,
        bids,
        offers: const [
          Bid(
            id: 'b1',
            jobId: '1',
            providerId: '2',
            amount: '2000.00',
            note: 'Extra plumbing work is required.',
            status: 'PENDING',
            provider: fakeProviderParticipant,
          ),
        ],
      );

      expect(find.text('Ram Bahadur'), findsOneWidget);
      expect(find.text('Rs. 2000.00'), findsOneWidget);
      expect(find.text('Extra plumbing work is required.'), findsOneWidget);
      expect(find.text('you offered Rs. 1500.00'), findsOneWidget);
      // The button names the number being agreed to, so accepting is never
      // a guess about which price is binding.
      expect(find.text('Accept Rs. 2000.00'), findsOneWidget);
      // A provider with no rating history yet is still told about
      // explicitly — its absence must read as a fact, not a missing
      // feature (see fakeProviderParticipant: unrated, no jobs done).
      expect(find.text('No ratings yet'), findsOneWidget);
      expect(find.text('No jobs completed yet'), findsOneWidget);
    });

    testWidgets("shows a rated, experienced provider's stats on their offer", (tester) async {
      final bids = FakeBidRepository();
      final ratedProvider = Participant(
        id: '2',
        fullName: 'Ram Bahadur',
        role: 'PROVIDER',
        ratingAvg: 4.8,
        ratingCount: 12,
        jobsCompletedCount: 9,
        createdAt: DateTime.now().subtract(const Duration(days: 400)),
      );
      await pumpDetails(
        tester,
        bids,
        offers: [
          Bid(
            id: 'b1',
            jobId: '1',
            providerId: '2',
            amount: '2000.00',
            status: 'PENDING',
            provider: ratedProvider,
          ),
        ],
      );

      // The rating renders as a real 5-star row (see SahayogStarRow), not
      // just a number — this asserts the row exists and carries the right
      // numeric label, plus the separately-rendered jobs/tenure text.
      expect(find.byType(SahayogStarRow), findsOneWidget);
      expect(find.text('4.8 (12)'), findsOneWidget);
      expect(find.text('9 jobs done · 1 year on Sahayog'), findsOneWidget);
    });

    testWidgets('an offer at the asking price is not labelled a counter-offer', (tester) async {
      final bids = FakeBidRepository();
      await pumpDetails(
        tester,
        bids,
        offers: const [
          Bid(
            id: 'b1',
            jobId: '1',
            providerId: '2',
            amount: '1500.00',
            status: 'PENDING',
            provider: fakeProviderParticipant,
          ),
        ],
      );

      expect(find.text('Happy with your price'), findsOneWidget);
      expect(find.text('Wants a different price'), findsNothing);
    });

    testWidgets('a superseded offer offers no accept button', (tester) async {
      // The client's screen may still show a price the provider has since
      // replaced. Acting on it must not be offered.
      final bids = FakeBidRepository();
      await pumpDetails(
        tester,
        bids,
        offers: const [
          Bid(
            id: 'b1',
            jobId: '1',
            providerId: '2',
            amount: '2000.00',
            status: 'SUPERSEDED',
            provider: fakeProviderParticipant,
          ),
        ],
      );

      expect(find.text('Replaced'), findsOneWidget);
      expect(find.textContaining('Accept Rs.'), findsNothing);
    });

    const offer = Bid(
      id: 'b1',
      jobId: '1',
      providerId: '2',
      amount: '2000.00',
      note: 'Extra plumbing work is required.',
      status: 'PENDING',
      provider: fakeProviderParticipant,
    );

    testWidgets('accepting an offer hires the provider and refreshes the screen', (tester) async {
      final bids = FakeBidRepository();
      await pumpDetails(tester, bids, offers: const [offer]);
      final requestsBeforeTap = bids.getJobBidsCallCount;

      await tester.ensureVisible(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();

      expect(bids.acceptedBids, ['b1']);
      expect(
        find.text('Hired at Rs. 2000.00. You can message each other now.'),
        findsOneWidget,
      );
      // The screen re-read its state rather than trusting the tap succeeded.
      expect(bids.getJobBidsCallCount, greaterThan(requestsBeforeTap));
    });

    testWidgets('declining an offer keeps the request open and refreshes the screen', (tester) async {
      final bids = FakeBidRepository();
      await pumpDetails(tester, bids, offers: const [offer]);
      final requestsBeforeTap = bids.getJobBidsCallCount;

      await tester.ensureVisible(find.text('Decline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();

      expect(bids.rejectedBids, ['b1']);
      expect(find.text('Offer declined. Your request stays open.'), findsOneWidget);
      expect(bids.getJobBidsCallCount, greaterThan(requestsBeforeTap));
    });

    testWidgets('a failed accept refreshes and says the offer moved on, not a guessed cause', (
      tester,
    ) async {
      final bids = FakeBidRepository()
        ..failure = const AppFailure(FailureKind.rejected, 'That offer was just withdrawn.');
      await pumpDetails(tester, bids, offers: const [offer]);
      final requestsBeforeTap = bids.getJobBidsCallCount;

      await tester.ensureVisible(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();

      // Deliberately not the raw AppFailure message: any failure here almost
      // always means the offer moved on, so the screen shows that and
      // refreshes rather than repeating the backend's specific wording.
      expect(
        find.text('This offer has changed. We have refreshed it — please look again.'),
        findsOneWidget,
      );
      expect(find.text('That offer was just withdrawn.'), findsNothing);
      expect(bids.getJobBidsCallCount, greaterThan(requestsBeforeTap));
    });

    testWidgets('a failed decline also shows the offer-changed fallback and refreshes', (tester) async {
      final bids = FakeBidRepository()..failure = const AppFailure(FailureKind.rejected, 'Gone.');
      await pumpDetails(tester, bids, offers: const [offer]);
      final requestsBeforeTap = bids.getJobBidsCallCount;

      await tester.ensureVisible(find.text('Decline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();

      expect(
        find.text('This offer has changed. We have refreshed it — please look again.'),
        findsOneWidget,
      );
      expect(bids.getJobBidsCallCount, greaterThan(requestsBeforeTap));
    });

    testWidgets('a non-AppFailure error gets the same honest fallback, not a crash', (tester) async {
      // The fallback message isn't gated on the error type — any failure
      // (network blip, decode error, whatever) reads as "the offer moved on"
      // rather than surfacing something raw or unhandled.
      final bids = FakeBidRepository()..failure = Exception('boom');
      await pumpDetails(tester, bids, offers: const [offer]);

      await tester.ensureVisible(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();

      expect(
        find.text('This offer has changed. We have refreshed it — please look again.'),
        findsOneWidget,
      );
    });

    testWidgets('the accept button disables itself mid-request so a jammed tap cannot double-fire', (
      tester,
    ) async {
      // Gated so the first request is still in flight when the second tap
      // lands — an unblocked fake would resolve too fast for this to prove
      // anything, since flutter_test drains pending microtasks on its own.
      final bids = FakeBidRepository()..respondGate = Completer<void>();
      await pumpDetails(tester, bids, offers: const [offer]);
      await tester.ensureVisible(find.text('Accept Rs. 2000.00'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accept Rs. 2000.00'));
      await tester.pump();
      // The button disables itself the moment a request starts — its label
      // is replaced by a spinner, so there is nothing left to tap a second
      // time even before the request resolves.
      expect(find.text('Accept Rs. 2000.00'), findsNothing);
      expect(bids.acceptedBids, ['b1']);

      bids.respondGate!.complete();
      await tester.pumpAndSettle();

      expect(bids.acceptedBids, ['b1']);
    });
  });

  group('the provider countering from the job-detail screen', () {
    Future<void> pumpJobDetail(WidgetTester tester, FakeBidRepository bids) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
            jobRepositoryProvider.overrideWithValue(FakeJobRepository(feed: const [_openJob])),
            jobAttachmentRepositoryProvider.overrideWithValue(FakeJobAttachmentRepository()),
            bidRepositoryProvider.overrideWithValue(bids),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProviderJobDetailScreen(job: _openJob)),
                  ),
                  child: const Text('Open job'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open job'));
      await tester.pumpAndSettle();
    }

    testWidgets('sending a price from the job-detail screen submits it and returns to the feed', (
      tester,
    ) async {
      final bids = FakeBidRepository();
      await pumpJobDetail(tester, bids);

      await tester.tap(find.text('Suggest price'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Your price (Rs.)'), '1800');
      await tester.enterText(_field('Why this price?'), 'Needs extra parts.');
      await tester.tap(find.text('Send to client'));
      await tester.pumpAndSettle();

      expect(bids.submitted, [(jobId: '1', amount: '1800', note: 'Needs extra parts.')]);
      expect(
        find.text('Price sent. The client will reply — see My Jobs.'),
        findsOneWidget,
      );
      // Popped back to the screen underneath — not stuck on the job detail.
      expect(find.text('Open job'), findsOneWidget);
      expect(find.byType(ProviderJobDetailScreen), findsNothing);
    });

    testWidgets('a failed price submission from the job-detail screen stays put and says so', (
      tester,
    ) async {
      final bids = FakeBidRepository()
        ..failure = const AppFailure(FailureKind.rejected, 'This job was just taken.');
      await pumpJobDetail(tester, bids);

      await tester.tap(find.text('Suggest price'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Your price (Rs.)'), '1800');
      await tester.tap(find.text('Send to client'));
      await tester.pumpAndSettle();

      expect(find.text('Unable to send your price. Please try again.'), findsOneWidget);
      // Stays on the job-detail screen — nothing to navigate back from since
      // nothing succeeded.
      expect(find.byType(ProviderJobDetailScreen), findsOneWidget);
    });
  });
}

class _NoConversation extends Conversation {
  const _NoConversation() : super(id: 'none', jobId: 'none', clientId: '1', providerId: '2');
}
