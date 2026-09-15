import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';

abstract class JobRepository {
  /// The discovery feed: open jobs the signed-in user could take, ranked by
  /// their registered services. Never gated on having chosen a service —
  /// `categoryIds` is only an explicit, user-chosen filter.
  ///
  /// `limit`/`offset` page the ranked feed; omitting them gets the backend's
  /// default page.
  Future<List<Job>> getJobs({List<String>? categoryIds, int? limit, int? offset});

  /// One job's current server-side state.
  Future<Job> getJob(String jobId);

  Future<List<Job>> getMyJobs();

  /// Every job the current provider has acted on, with its stage.
  Future<List<JobEngagement>> getMyEngagements();

  Future<Job> createJob({
    required String title,
    required String description,
    required String categoryId,
    required String offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
  });

  /// Moves a DRAFT job to PUBLISHED, making it visible to providers.
  Future<Job> publishJob(String jobId);

  /// The client editing their own job. Only the fields passed are changed;
  /// legal only while the job is still open for negotiation (before a bid
  /// is accepted) — the backend rejects anything else.
  Future<Job> editJob({
    required String jobId,
    String? description,
    String? offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
  });

  /// The client cancelling their own job. [reason] is optional before a bid
  /// is accepted and required once a provider has been hired — the backend
  /// enforces which.
  Future<Job> cancelJob({required String jobId, String? reason});

  /// The client deleting a request that was never actually posted —
  /// DRAFT-only, a real hard delete.
  Future<void> deleteJob(String jobId);
}
