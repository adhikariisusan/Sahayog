import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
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
