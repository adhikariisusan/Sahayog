import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_payment.dart';

/// The PROVIDER-side job actions — distinct from the generic client-only
/// job status transitions (see JobRepository.publishJob).
abstract class JobLifecycleRepository {
  Future<Job> startWork(String jobId);

  /// Marks the work finished. The job is NOT closed by this — payment still
  /// has to be confirmed.
  Future<Job> completeWork(String jobId);

  /// The provider confirming they were paid — their half of the
  /// Dual-Handshake settlement. Closes the job only once the client's half
  /// ([confirmJobDone]) is also in.
  Future<JobPayment> confirmPaymentReceived(String jobId);

  /// The client confirming they received the work and paid for it — their
  /// half of the Dual-Handshake settlement. Closes the job only once the
  /// provider's half ([confirmPaymentReceived]) is also in.
  Future<JobPayment> confirmJobDone(String jobId);

  /// Either party flagging that the other side's confirmation doesn't match
  /// what actually happened. Only legal once the job is COMPLETED; moves it
  /// to DISPUTED, where only an admin can move it on.
  Future<Job> raiseDispute(String jobId);

  Future<JobPayment?> getPayment(String jobId);

  /// The client's one-time 1-5 star rating of the provider, once the job is
  /// CLOSED. The backend returns just the rating record, not the job — the
  /// caller invalidates and re-fetches the job afterwards to see
  /// `Job.ratingStars` set, same as every other action on this screen.
  Future<void> rateProvider(String jobId, int stars);
}
