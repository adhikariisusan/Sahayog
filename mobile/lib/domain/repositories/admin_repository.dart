import 'package:sahayog_mobile/domain/entities/disputed_job.dart';

abstract class AdminRepository {
  /// Every job currently DISPUTED, for an admin to find work to do.
  Future<List<DisputedJob>> fetchDisputedJobs();

  /// Settles a DISPUTED job. `outcome` is `"CLOSE"` (this is legitimately
  /// done — forces the job closed) or `"REOPEN"` (not resolved yet — sends
  /// it back to in-progress and clears any prior payment confirmation).
  /// `note` is always required — an admin overriding two people's account
  /// of what happened is owed a real explanation, on the record.
  Future<void> resolveDispute(String jobId, {required String outcome, required String note});
}
