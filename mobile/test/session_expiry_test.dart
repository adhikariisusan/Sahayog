import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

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
}
