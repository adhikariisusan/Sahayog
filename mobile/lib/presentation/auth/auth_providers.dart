import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/google_sign_in_client.dart';
import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/session_aware_http_client.dart';
import 'package:sahayog_mobile/data/repositories/auth_repository_impl.dart';
import 'package:sahayog_mobile/domain/repositories/auth_repository.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

/// Login and register deliberately skip [sessionHttpClientProvider] — a 401
/// from /login means a wrong password, not an expired session — but they
/// still go through the resilient transport, so a login attempt with no
/// signal fails fast with a typed offline error instead of hanging.
final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>(
  (ref) => AuthRemoteDataSource(client: ref.watch(baseHttpClientProvider)),
);

final googleSignInClientProvider = Provider<GoogleSignInClient>((ref) => GoogleSignInClient());

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    ref.watch(authRemoteDataSourceProvider),
    ref.watch(tokenStorageProvider),
    ref.watch(googleSignInClientProvider),
  );
});

/// Whether a token is currently stored. Invalidate this after login,
/// register, or logout to make `AuthGate` re-check and rebuild.
final isLoggedInProvider = FutureProvider<bool>((ref) {
  return ref.watch(authRepositoryProvider).isLoggedIn();
});

/// An [http.Client] for data sources that require an active session (jobs,
/// bids — not auth itself: a 401 from /login just means a wrong password,
/// not an expired session, so `authRemoteDataSourceProvider` deliberately
/// doesn't use this). On any 401, clears the stored token and resets every
/// account-scoped provider — the exact same reaction a manual logout
/// triggers (see `resetSessionScopedProviders`, which also invalidates
/// `isLoggedInProvider`, routing `AuthGate` back to `AuthScreen`) — so a
/// 401 can never leave one account's cached jobs, chats or notifications
/// sitting around for whoever logs in next.
///
/// Guarded to run only once per expired session (checked by re-reading the
/// token, not a plain flag, so it naturally re-arms after the next login):
/// once the session is actually gone, every screen still on it keeps
/// failing with 401 too, and each of those would otherwise re-trigger this
/// same reset — including on providers `resetSessionScopedProviders` itself
/// invalidates, which, if still actively watched, refetch immediately and
/// 401 again, cascading. Bailing out once the token is already cleared
/// breaks that cascade while still performing the reset exactly once.
final sessionHttpClientProvider = Provider<http.Client>((ref) {
  return SessionAwareHttpClient(ref.watch(baseHttpClientProvider), () async {
    final tokenStorage = ref.read(tokenStorageProvider);
    if (await tokenStorage.read() == null) return;
    await tokenStorage.clear();
    resetSessionScopedProviders(ref.container);
  });
});
