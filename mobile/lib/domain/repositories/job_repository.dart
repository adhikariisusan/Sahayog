import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';

abstract class JobRepository {
  /// The discovery feed: open jobs the signed-in user could take, ranked by
  /// their registered services. Never gated on having chosen a service —
  /// `categoryIds` is only an explicit, user-chosen filter.
  Future<List<Job>> getJobs({List<String>? categoryIds});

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
}
