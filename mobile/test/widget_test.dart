import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/client/client_home_screen.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';

import 'fakes.dart';

Future<void> _pumpAuthenticated(
  WidgetTester tester, {
  required FakeUserRepository userRepository,
  http.Client? jobsClient,
  List<dynamic>? providerCategories,
}) async {
  final mockClient = jobsClient ?? MockClient((request) async => http.Response('[]', 200));
  await pumpAppPastSplash(
    tester,
    ProviderScope(
      overrides: [
        isLoggedInProvider.overrideWith((ref) async => true),
        userRepositoryProvider.overrideWithValue(userRepository),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(
          FakeProviderCategoryRepository(providerCategories?.cast() ?? const []),
        ),
        bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
        jobRemoteDataSourceProvider.overrideWithValue(
          JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
        ),
      ],
      child: const SahayogApp(),
    ),
  );
}

void main() {
  testWidgets('a logged-in client lands on the Client Home screen with categories', (
    WidgetTester tester,
  ) async {
    await _pumpAuthenticated(tester, userRepository: FakeUserRepository(fakeClientUser));

    expect(find.byType(ClientHomeScreen), findsOneWidget);
    expect(find.text('Categories'), findsWidgets);
    expect(find.text(fakeCategory.name), findsWidgets);
  });

  testWidgets('a logged-in provider lands on the Provider Home job feed', (WidgetTester tester) async {
    await _pumpAuthenticated(
      tester,
      userRepository: FakeUserRepository(fakeProviderUser),
      providerCategories: [fakeCategory],
    );

    expect(find.byType(ProviderHomeScreen), findsOneWidget);
    expect(find.text('Jobs you can take'), findsOneWidget);
  });

  testWidgets('provider job feed shows jobs returned by the API', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "title": "Cook lunch", "description": "For 15 people", "category_id": 1, "offered_amount": "3000.00", "status": "PUBLISHED"}]',
        200,
      );
    });

    await _pumpAuthenticated(
      tester,
      userRepository: FakeUserRepository(fakeProviderUser),
      providerCategories: [fakeCategory],
      jobsClient: mockClient,
    );

    expect(find.text('Cook lunch'), findsOneWidget);
    expect(find.text('Take this job'), findsOneWidget);
    expect(find.text('Suggest price'), findsOneWidget);
  });

  testWidgets('a provider with no services still sees every open job', (WidgetTester tester) async {
    // The reported bug: with no category selected the feed showed a "choose
    // your services" empty state and no jobs at all, so a provider who
    // hadn't set up their profile saw an empty marketplace. Services rank
    // the feed; they must never gate it.
    final mockClient = MockClient((request) async {
      return http.Response(
        '[{"id": 1, "title": "Cook lunch", "description": "For 15 people", "category_id": 1, '
        '"offered_amount": "3000.00", "status": "PUBLISHED", "matches_my_services": false}]',
        200,
      );
    });

    await _pumpAuthenticated(
      tester,
      userRepository: FakeUserRepository(fakeProviderUser),
      jobsClient: mockClient,
    );

    expect(find.text('Cook lunch'), findsOneWidget);
    expect(find.text('Take this job'), findsOneWidget);
    // The prompt to add services is still offered — as a hint, not a wall.
    expect(find.text('Add your services to see matching jobs first'), findsOneWidget);
  });

  testWidgets('the job feed is fetched without any category filter', (WidgetTester tester) async {
    // Proves the fix at the request level, not just the pixel level: the app
    // no longer sends the provider's categories as a filter at all — the
    // server ranks by them and returns every open job regardless. (The feed
    // does carry pagination params now — see the pagination tests — so this
    // only asserts `category_id` is absent, not that the query is empty.)
    final requestedUris = <Uri>[];
    final mockClient = MockClient((request) async {
      requestedUris.add(request.url);
      return http.Response('[]', 200);
    });

    await _pumpAuthenticated(
      tester,
      userRepository: FakeUserRepository(fakeProviderUser),
      providerCategories: [fakeCategory],
      jobsClient: mockClient,
    );

    final feedRequests = requestedUris.where((u) => u.path.endsWith('/jobs')).toList();
    expect(feedRequests, isNotEmpty);
    expect(feedRequests.every((u) => !u.queryParameters.containsKey('category_id')), isTrue);
  });

  testWidgets('client bottom navigation switches to the Categories tab', (WidgetTester tester) async {
    await _pumpAuthenticated(tester, userRepository: FakeUserRepository(fakeClientUser));

    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();

    expect(find.text('All Services'), findsOneWidget);
  });
}
