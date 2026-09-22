// Nothing polls while the app sits in the background, so whatever a screen
// last fetched can go stale — a new bid, a message, a notification, all
// silently missed. The app must refresh its data the moment it's visible
// again, not just wait for the next manual pull-to-refresh.
import 'package:flutter/material.dart';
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
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';

import 'fakes.dart';

void main() {
  testWidgets('returning the app to the foreground re-fetches the job feed', (tester) async {
    var requestCount = 0;
    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/jobs')) requestCount++;
      return http.Response('[]', 200);
    });

    await pumpAppPastSplash(
      tester,
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeProviderUser)),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
          providerCategoryRepositoryProvider.overrideWithValue(
            FakeProviderCategoryRepository([fakeCategory]),
          ),
          bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient, tokenStorage: InMemoryTokenStorage()),
          ),
        ],
        child: const SahayogApp(),
      ),
    );

    final fetchesBeforeResume = requestCount;
    expect(fetchesBeforeResume, greaterThan(0));

    // Simulate the app going to the background and coming back — the
    // shortest valid transition pair `AppLifecycleListener` accepts.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(requestCount, greaterThan(fetchesBeforeResume));
  });
}
