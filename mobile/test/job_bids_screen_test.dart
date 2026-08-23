import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/bid_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_bids_screen.dart';

import 'fakes.dart';

const _job = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  category: 'PLUMBING',
  askingPrice: '150.00',
  status: 'BIDS_RECEIVED',
);

Future<void> _pump(WidgetTester tester, http.Client bidsClient) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bidRepositoryProvider.overrideWithValue(
          BidRepositoryImpl(BidRemoteDataSource(client: bidsClient, tokenStorage: InMemoryTokenStorage())),
        ),
      ],
      child: const MaterialApp(home: JobBidsScreen(job: _job)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists bids returned by the backend', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/jobs/1/bids');
      return http.Response(
        '[{"id": 1, "job_id": 1, "provider_id": 2, "amount": "140.00", "status": "PENDING"},'
        '{"id": 2, "job_id": 1, "provider_id": 3, "amount": "150.00", "status": "PENDING"}]',
        200,
      );
    });

    await _pump(tester, mockClient);

    expect(find.text('140.00'), findsOneWidget);
    expect(find.text('150.00'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accept'), findsNWidgets(2));
  });

  testWidgets('a non-PENDING bid renders with no Accept button', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "job_id": 1, "provider_id": 2, "amount": "140.00", "status": "REJECTED"}]',
        200,
      );
    });

    await _pump(tester, mockClient);

    expect(find.text('140.00'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accept'), findsNothing);
  });

  testWidgets('tapping Accept calls the accept endpoint', (WidgetTester tester) async {
    var acceptCalled = false;
    final mockClient = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response(
          '[{"id": 1, "job_id": 1, "provider_id": 2, "amount": "140.00", "status": "PENDING"}]',
          200,
        );
      }
      expect(request.method, 'POST');
      expect(request.url.path, '/jobs/1/bids/1/accept');
      acceptCalled = true;
      return http.Response(
        '{"id": 1, "job_id": 1, "provider_id": 2, "amount": "140.00", "status": "ACCEPTED"}',
        200,
      );
    });

    await _pump(tester, mockClient);
    await tester.tap(find.widgetWithText(FilledButton, 'Accept'));
    await tester.pumpAndSettle();

    expect(acceptCalled, isTrue);
  });

  testWidgets('a 403 from accept is surfaced as on-screen text', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response(
          '[{"id": 1, "job_id": 1, "provider_id": 2, "amount": "140.00", "status": "PENDING"}]',
          200,
        );
      }
      return http.Response('{"detail": "Only the job\'s client can accept a bid"}', 403);
    });

    await _pump(tester, mockClient);
    await tester.tap(find.widgetWithText(FilledButton, 'Accept'));
    await tester.pumpAndSettle();

    expect(find.textContaining("Only the job's client can accept a bid"), findsOneWidget);
    expect(find.byType(JobBidsScreen), findsOneWidget);
  });
}
