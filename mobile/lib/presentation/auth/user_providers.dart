import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/user_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/user_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/entities/user_stats.dart';
import 'package:sahayog_mobile/domain/repositories/user_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final userRemoteDataSourceProvider = Provider<UserRemoteDataSource>((ref) {
  return UserRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepositoryImpl(ref.watch(userRemoteDataSourceProvider));
});

/// The signed-in user's profile, including their role — the single source
/// of truth for whether [AuthGate] routes into the Client or Provider
/// experience. Invalidate alongside `isLoggedInProvider` on logout.
final currentUserProvider = FutureProvider<User>((ref) {
  return ref.watch(userRepositoryProvider).getMe();
});

/// The signed-in user's own activity summary (a provider's bid/hire/
/// complete funnel, or a client's request history) — shown on Profile.
final userStatsProvider = FutureProvider.autoDispose<UserStats>((ref) {
  return ref.watch(userRepositoryProvider).getMyStats();
});
