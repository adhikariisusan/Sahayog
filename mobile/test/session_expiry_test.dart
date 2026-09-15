import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';

import 'fakes.dart';

/// Exercises the real provider wiring (sessionHttpClientProvider,
/// userRemoteDataSourceProvider, isLoggedInProvider, AuthGate) end to end —
/// only the innermost transport is swapped out, not the interceptor logic
/// itself, so this actually proves a 401 anywhere logs the user out rather
/// than just proving `SessionAwareHttpClient`'s mechanics in isolation
/// (that's `session_aware_http_client_test.dart`). The 401 fires from
/// whichever request `_RoleGate`/the landed screen happens to make first
/// (`/users/me` or `/categories`) — which one doesn't matter, since any
/// 401 anywhere triggers the same logout.
void main() {
  testWidgets('a 401 from any authenticated request clears the token and returns to the auth screen', (
    WidgetTester tester,
  ) async {
    final tokenStorage = InMemoryTokenStorage();
    await tokenStorage.save('some-token');
    final mockClient = MockClient((request) async {
      return http.Response('{"detail": "Could not validate credentials"}', 401);
    });

    await pumpAppPastSplash(
      tester,
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(tokenStorage),
          baseHttpClientProvider.overrideWithValue(mockClient),
        ],
        child: const SahayogApp(),
      ),
    );

    expect(find.text('Log in'), findsWidgets);
    expect(await tokenStorage.read(), isNull);
  });

  test(
    'a 401 resets account-scoped providers exactly like an explicit logout — '
    'the cross-account leak this guards against',
    () async {
      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.save('account-a-token');
      var summaryRequests = 0;
      // /notifications/summary always succeeds with account A's data; any
      // other authenticated request 401s — proves the reset reacts to a
      // 401 from anywhere, not just from the provider under test.
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/notifications/summary')) {
          summaryRequests++;
          return http.Response('{"unread_total":3,"unread_messages":0,"unread_by_job":{}}', 200);
        }
        return http.Response('{"detail":"Could not validate credentials"}', 401);
      });

      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(tokenStorage),
          baseHttpClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      // Account A's data is fetched and cached, same as any normal session.
      final summary = await container.read(notificationSummaryProvider.future);
      expect(summary.unreadTotal, 3);
      expect(summaryRequests, 1);

      // A completely unrelated request 401s. Called directly on the
      // repository rather than through `myJobsProvider.future` deliberately
      // — that provider is itself one of the ones the reset below
      // invalidates, and racing a provider's own invalidation against a
      // test still awaiting its now-superseded `.future` is a test-harness
      // hazard to avoid, not something worth asserting on.
      try {
        await container.read(jobRepositoryProvider).getMyJobs();
      } catch (_) {
        // Expected — the mock 401s. What matters here is what it triggers.
      }
      // onUnauthorized is deliberately fire-and-forget inside
      // SessionAwareHttpClient — give its awaits a turn to complete, same
      // as session_aware_http_client_test.dart does.
      await Future<void>.delayed(Duration.zero);

      expect(await tokenStorage.read(), isNull);
      expect(await container.read(isLoggedInProvider.future), isFalse);

      // The actual regression check: notificationSummaryProvider must have
      // been invalidated by the 401, not left serving account A's cached
      // value for whoever logs in next — re-reading it must issue a fresh
      // request rather than returning the stale cache.
      await container.read(notificationSummaryProvider.future);
      expect(summaryRequests, 2);
    },
  );
}
