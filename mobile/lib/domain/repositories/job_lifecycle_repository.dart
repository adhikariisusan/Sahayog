import 'package:sahayog_mobile/domain/entities/job.dart';

/// The PROVIDER-side job actions — distinct from the generic client-only
/// job status transitions (see JobRepository.publishJob).
abstract class JobLifecycleRepository {
  Future<Job> startWork(String jobId);

  Future<Job> completeWork(String jobId);
}
