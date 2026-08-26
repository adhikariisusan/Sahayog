import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/job_lifecycle_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/job_lifecycle_repository_impl.dart';
import 'package:sahayog_mobile/domain/repositories/job_lifecycle_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final jobLifecycleRemoteDataSourceProvider = Provider<JobLifecycleRemoteDataSource>((ref) {
  return JobLifecycleRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final jobLifecycleActionsProvider = Provider<JobLifecycleRepository>((ref) {
  return JobLifecycleRepositoryImpl(ref.watch(jobLifecycleRemoteDataSourceProvider));
});
