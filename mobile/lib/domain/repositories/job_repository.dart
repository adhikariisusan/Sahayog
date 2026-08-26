import 'package:sahayog_mobile/domain/entities/job.dart';

abstract class JobRepository {
  Future<List<Job>> getJobs({List<String>? categoryIds});

  Future<List<Job>> getMyJobs();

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
