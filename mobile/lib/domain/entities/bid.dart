class Bid {
  const Bid({
    required this.id,
    required this.jobId,
    required this.providerId,
    required this.amount,
    required this.status,
  });

  final String id;
  final String jobId;
  final String providerId;

  /// Kept as the raw decimal string the backend returns (e.g. "150.00")
  /// rather than a double, to avoid floating-point precision drift on a
  /// money value — mirrors the backend's own `Numeric(10, 2)` handling.
  final String amount;

  /// Raw backend value ("PENDING", "ACCEPTED", "REJECTED", "WITHDRAWN") —
  /// kept as a String rather than a Dart enum, mirroring how [Job.status]
  /// is already handled in this codebase.
  final String status;
}
