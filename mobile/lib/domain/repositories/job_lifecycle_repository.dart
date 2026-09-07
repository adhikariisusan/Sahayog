import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_payment.dart';

/// The PROVIDER-side job actions — distinct from the generic client-only
/// job status transitions (see JobRepository.publishJob).
abstract class JobLifecycleRepository {
  Future<Job> startWork(String jobId);

  /// Marks the work finished. The job is NOT closed by this — payment still
  /// has to be confirmed.
  Future<Job> completeWork(String jobId);

  /// The provider confirming they were paid, which closes the job.
  Future<JobPayment> confirmPaymentReceived(String jobId);

  Future<JobPayment?> getPayment(String jobId);
}
