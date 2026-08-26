import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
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
    expect(find.text('Find work near you'), findsOneWidget);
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
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Suggest Price'), findsOneWidget);
  });

  testWidgets('provider with no selected services sees an empty-state prompt instead of a job list', (
    WidgetTester tester,
  ) async {
    await _pumpAuthenticated(tester, userRepository: FakeUserRepository(fakeProviderUser));

    expect(find.text('No services selected'), findsOneWidget);
  });

  testWidgets('client bottom navigation switches to the Categories tab', (WidgetTester tester) async {
    await _pumpAuthenticated(tester, userRepository: FakeUserRepository(fakeClientUser));

    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();

    expect(find.text('All Services'), findsOneWidget);
  });
}
