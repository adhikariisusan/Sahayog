import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/job_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';
import 'package:sahayog_mobile/domain/repositories/job_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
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

/// The current CLIENT's own requests — backs the My Requests screen.
final myJobsProvider = FutureProvider<List<Job>>((ref) {
  return ref.watch(jobRepositoryProvider).getMyJobs();
});

/// The PROVIDER's discovery feed: open jobs they could take, ranked by the
/// services they registered.
///
/// Takes no category argument. The server already knows which services this
/// provider offers and orders the feed accordingly — and, crucially, still
/// returns every open job when they have chosen none, so a blank profile
/// can no longer look like an empty marketplace.
final providerFeedJobsProvider = FutureProvider<List<Job>>((ref) {
  return ref.watch(jobRepositoryProvider).getJobs();
});

/// Every job this provider has acted on, with the stage it is at — the
/// backend decides the stage, so both sides describe a job the same way.
final myEngagementsProvider = FutureProvider<List<JobEngagement>>((ref) {
  return ref.watch(jobRepositoryProvider).getMyEngagements();
});

/// One job's current server-side state.
///
/// Screens that can act on a job watch this rather than trusting the `Job`
/// they were handed on navigation — by the time someone taps a button, that
/// snapshot may be minutes old and the job may already be taken.
final jobDetailProvider = FutureProvider.autoDispose.family<Job, String>((ref, jobId) {
  cacheFor(ref);
  return ref.watch(jobRepositoryProvider).getJob(jobId);
});
