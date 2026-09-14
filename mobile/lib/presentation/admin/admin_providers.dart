import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/admin_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/admin_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/domain/repositories/admin_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final adminRemoteDataSourceProvider = Provider<AdminRemoteDataSource>((ref) {
  return AdminRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepositoryImpl(ref.watch(adminRemoteDataSourceProvider));
});

/// `autoDispose`: this is a rarely-visited admin queue, not session-wide
/// state like the current user or notifications — no need to keep it
/// cached once nobody's looking at it.
final disputedJobsProvider = FutureProvider.autoDispose<List<DisputedJob>>((ref) {
  return ref.watch(adminRepositoryProvider).fetchDisputedJobs();
});
