/// Proof that a job was paid for.
///
/// Payment happens outside the app for now, so this records the provider's
/// confirmation that they received it. [method] and [externalReference] are
/// already here so a real gateway later writes the same record from a
/// webhook instead of from a provider tap — the job lifecycle doesn't change.
class JobPayment {
  const JobPayment({
    required this.id,
    required this.jobId,
    required this.amount,
    required this.method,
    this.externalReference,
  });

  final String id;
  final String jobId;
  final String amount;

  /// Raw backend value: "CASH_ON_COMPLETION" today, "GATEWAY" later.
  final String method;
  final String? externalReference;
}
