import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/job_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/repositories/job_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final jobRemoteDataSourceProvider = Provider<JobRemoteDataSource>((ref) {
  return JobRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final jobRepositoryProvider = Provider<JobRepository>((ref) {
  return JobRepositoryImpl(ref.watch(jobRemoteDataSourceProvider));
});

final jobsProvider = FutureProvider<List<Job>>((ref) {
  return ref.watch(jobRepositoryProvider).getJobs();
});

/// The current CLIENT's own requests — backs the My Requests screen.
final myJobsProvider = FutureProvider<List<Job>>((ref) {
  return ref.watch(jobRepositoryProvider).getMyJobs();
});

/// Jobs matching a PROVIDER's selected categories — backs the Provider job
/// feed. `null`/empty category ids returns every open job.
final providerFeedJobsProvider = FutureProvider.family<List<Job>, List<String>?>((ref, categoryIds) {
  return ref.watch(jobRepositoryProvider).getJobs(categoryIds: categoryIds);
});
