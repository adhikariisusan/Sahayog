import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/create_job_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/job_bids_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/submit_bid_screen.dart';
import 'package:sahayog_mobile/presentation/mode/mode_providers.dart';

import 'fakes.dart';

void main() {
  testWidgets('shows jobs returned by the API', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/jobs');
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", '
        '"category": "PLUMBING", "asking_price": "100.00", "status": "PUBLISHED"}]',
        200,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.buy)),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fix leaking sink'), findsOneWidget);
    expect(find.text('PUBLISHED'), findsOneWidget);
  });

  testWidgets('shows an error message when the API call fails', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response('Internal Server Error', 500);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.buy)),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed to load jobs'), findsOneWidget);
  });

  testWidgets('buy mode shows the create-job FAB', (WidgetTester tester) async {
    final mockClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.buy)),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.add), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.byType(CreateJobScreen), findsOneWidget);
  });

  testWidgets('sell mode does not show the create-job FAB', (WidgetTester tester) async {
    final mockClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.sell)),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('sell mode tapping a job opens the submit bid screen for it', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", '
        '"category": "PLUMBING", "asking_price": "100.00", "status": "PUBLISHED"}]',
        200,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.sell)),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fix leaking sink'));
    await tester.pumpAndSettle();

    expect(find.byType(SubmitBidScreen), findsOneWidget);
    expect(find.text('Bid on Fix leaking sink'), findsOneWidget);
  });

  testWidgets('buy mode tapping a job opens the bids screen instead of the submit bid screen', (
    WidgetTester tester,
  ) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", '
        '"category": "PLUMBING", "asking_price": "100.00", "status": "PUBLISHED"}]',
        200,
      );
    });
    final bidsClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.buy)),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
          bidRemoteDataSourceProvider.overrideWithValue(
            BidRemoteDataSource(client: bidsClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fix leaking sink'));
    await tester.pumpAndSettle();

    expect(find.byType(SubmitBidScreen), findsNothing);
    expect(find.byType(JobBidsScreen), findsOneWidget);
  });

  testWidgets('no stored mode shows the mode picker instead of the home screen', (WidgetTester tester) async {
    final mockClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage()),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('What do you want to do?'), findsOneWidget);

    await tester.tap(find.text('Buy — post a job'));
    await tester.pumpAndSettle();

    expect(find.text('What do you want to do?'), findsNothing);
  });
}
