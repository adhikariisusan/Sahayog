import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';
import 'package:sahayog_mobile/presentation/mode/mode_providers.dart';

import 'fakes.dart';

/// Exercises the real provider wiring (sessionHttpClientProvider,
/// jobRemoteDataSourceProvider, isLoggedInProvider, AuthGate) end to end —
/// only the innermost transport is swapped out, not the interceptor logic
/// itself, so this actually proves a 401 anywhere logs the user out rather
/// than just proving `SessionAwareHttpClient`'s mechanics in isolation
/// (that's `session_aware_http_client_test.dart`).
void main() {
  testWidgets('a 401 from any authenticated request clears the token and returns to the auth screen', (
    WidgetTester tester,
  ) async {
    final tokenStorage = InMemoryTokenStorage();
    await tokenStorage.save('some-token');
    final mockClient = MockClient((request) async {
      return http.Response('{"detail": "Could not validate credentials"}', 401);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(tokenStorage),
          modeStorageProvider.overrideWithValue(InMemoryModeStorage(initial: MarketplaceMode.buy)),
          baseHttpClientProvider.overrideWithValue(mockClient),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Log in'), findsWidgets);
    expect(await tokenStorage.read(), isNull);
  });
}
