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
    this.method,
    this.clientConfirmedAt,
    this.providerConfirmedAt,
    this.externalReference,
  });

  final String id;
  final String jobId;
  final String amount;

  /// Raw backend value: "CASH_ON_COMPLETION" today, "GATEWAY" later. Only
  /// set once the provider has confirmed — null until then, since the
  /// client's confirmation doesn't carry a method.
  final String? method;

  /// When each side confirmed — independent, either can be null while the
  /// other is set.
  final DateTime? clientConfirmedAt;
  final DateTime? providerConfirmedAt;

  final String? externalReference;
}
