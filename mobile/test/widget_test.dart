import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/user_role.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/create_job_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/submit_bid_screen.dart';

import 'fakes.dart';

void main() {
  testWidgets('shows jobs returned by the API', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/jobs');
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", "status": "PUBLISHED"}]',
        200,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          currentRoleProvider.overrideWith((ref) async => UserRole.client),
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
          currentRoleProvider.overrideWith((ref) async => UserRole.client),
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

  testWidgets('a client sees the create-job FAB', (WidgetTester tester) async {
    final mockClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          currentRoleProvider.overrideWith((ref) async => UserRole.client),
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

  testWidgets('a provider does not see the create-job FAB', (WidgetTester tester) async {
    final mockClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          currentRoleProvider.overrideWith((ref) async => UserRole.provider),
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

  testWidgets('a provider tapping a job opens the submit bid screen for it', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", "status": "PUBLISHED"}]',
        200,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          currentRoleProvider.overrideWith((ref) async => UserRole.provider),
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

  testWidgets('a client tapping a job does not open the submit bid screen', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", "status": "PUBLISHED"}]',
        200,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          currentRoleProvider.overrideWith((ref) async => UserRole.client),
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

    expect(find.byType(SubmitBidScreen), findsNothing);
  });
}
