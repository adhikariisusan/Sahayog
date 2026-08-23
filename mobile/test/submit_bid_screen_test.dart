import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/bid_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/submit_bid_screen.dart';

import 'fakes.dart';

const _job = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  category: 'PLUMBING',
  askingPrice: '150.00',
  status: 'PUBLISHED',
);

Future<void> _pumpFromOpenButton(WidgetTester tester, http.Client bidsClient) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bidRepositoryProvider.overrideWithValue(
          BidRepositoryImpl(BidRemoteDataSource(client: bidsClient, tokenStorage: InMemoryTokenStorage())),
        ),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubmitBidScreen(job: _job))),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('submits a counter offer and pops back on success', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/jobs/1/bids');
      return http.Response(
        '{"id": 1, "job_id": 1, "provider_id": 2, "amount": "140.00", "status": "PENDING"}',
        201,
      );
    });

    await _pumpFromOpenButton(tester, mockClient);

    expect(find.text('Bid on Fix leaking sink'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Bid amount'), '140.00');
    await tester.tap(find.widgetWithText(FilledButton, 'Submit counter offer'));
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget);
    expect(find.byType(SubmitBidScreen), findsNothing);
  });

  testWidgets('accept asking price button submits the job asking price without the amount field', (
    WidgetTester tester,
  ) async {
    String? sentBody;
    final mockClient = MockClient((request) async {
      sentBody = request.body;
      return http.Response(
        '{"id": 1, "job_id": 1, "provider_id": 2, "amount": "150.00", "status": "PENDING"}',
        201,
      );
    });

    await _pumpFromOpenButton(tester, mockClient);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Accept asking price (150.00)'));
    await tester.pumpAndSettle();

    expect(sentBody, '{"amount":"150.00"}');
    expect(find.text('open'), findsOneWidget);
    expect(find.byType(SubmitBidScreen), findsNothing);
  });

  testWidgets('shows the backend error and stays on screen when bidding fails', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response('{"detail": "Job is not open for bids"}', 400);
    });

    await _pumpFromOpenButton(tester, mockClient);

    await tester.enterText(find.widgetWithText(TextFormField, 'Bid amount'), '150.00');
    await tester.tap(find.widgetWithText(FilledButton, 'Submit counter offer'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Job is not open for bids'), findsOneWidget);
    expect(find.byType(SubmitBidScreen), findsOneWidget);
  });

  testWidgets('non-positive amount fails validation without calling the API', (WidgetTester tester) async {
    var wasCalled = false;
    final mockClient = MockClient((request) async {
      wasCalled = true;
      return http.Response('{}', 201);
    });

    await _pumpFromOpenButton(tester, mockClient);

    await tester.enterText(find.widgetWithText(TextFormField, 'Bid amount'), '0');
    await tester.tap(find.widgetWithText(FilledButton, 'Submit counter offer'));
    await tester.pumpAndSettle();

    expect(wasCalled, isFalse);
    expect(find.text('Enter a valid amount greater than 0'), findsOneWidget);
  });
}
