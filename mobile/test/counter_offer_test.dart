// The counter-offer flow: a price with a reason, no accidental acceptance,
// and no duplicate offers from a jammed button.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';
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
  });
}

class _NoConversation extends Conversation {
  const _NoConversation() : super(id: 'none', jobId: 'none', clientId: '1', providerId: '2');
}
