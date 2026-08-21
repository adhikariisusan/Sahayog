import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/session_aware_http_client.dart';
import 'package:sahayog_mobile/data/repositories/auth_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/user_role.dart';
import 'package:sahayog_mobile/domain/repositories/auth_repository.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) => AuthRemoteDataSource());

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(ref.watch(authRemoteDataSourceProvider), ref.watch(tokenStorageProvider));
});

/// Whether a token is currently stored. Invalidate this after login,
/// register, or logout to make `AuthGate` re-check and rebuild.
final isLoggedInProvider = FutureProvider<bool>((ref) {
  return ref.watch(authRepositoryProvider).isLoggedIn();
});

/// The logged-in user's role, decoded from the stored token — used to gate
/// role-specific UI (e.g. "create job" vs "submit bid"). Invalidate
/// alongside `isLoggedInProvider` after login/register/logout.
final currentRoleProvider = FutureProvider<UserRole?>((ref) {
  return ref.watch(authRepositoryProvider).currentRole();
});

/// An [http.Client] for data sources that require an active session (jobs,
/// bids — not auth itself: a 401 from /login just means a wrong password,
/// not an expired session, so `authRemoteDataSourceProvider` deliberately
/// doesn't use this). On any 401, clears the stored token and invalidates
/// `isLoggedInProvider`/`currentRoleProvider` — the same reaction a manual
/// logout triggers — so `AuthGate` routes back to `AuthScreen` on its own,
/// without every call site having to special-case a 401.
final sessionHttpClientProvider = Provider<http.Client>((ref) {
  return SessionAwareHttpClient(ref.watch(baseHttpClientProvider), () async {
    await ref.read(tokenStorageProvider).clear();
    ref.invalidate(isLoggedInProvider);
    ref.invalidate(currentRoleProvider);
  });
});
