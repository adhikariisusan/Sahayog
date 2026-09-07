import 'package:sahayog_mobile/domain/entities/participant.dart';

/// One provider's offer on a job.
///
/// A provider has at most one live (PENDING) offer per job — the backend
/// enforces that with a partial unique index, so this is a fact about the
/// data, not a hope about the UI.
class Bid {
  const Bid({
    required this.id,
    required this.jobId,
    required this.providerId,
    required this.amount,
    required this.status,
    this.note,
    this.provider,
  });

  final String id;
  final String jobId;
  final String providerId;

  /// Kept as the raw decimal string the backend returns (e.g. "150.00")
  /// rather than a double, to avoid floating-point precision drift on a
  /// money value — mirrors the backend's own `Numeric(10, 2)` handling.
  final String amount;

  /// Why the provider is proposing this price. Persisted with the offer, so
  /// it is still there after a refresh, a re-login, or when the negotiation
  /// is reviewed later.
  final String? note;

  /// Raw backend value ("PENDING", "ACCEPTED", "REJECTED", "WITHDRAWN",
  /// "SUPERSEDED") — kept as a String rather than a Dart enum, mirroring how
  /// [Job.status] is already handled in this codebase.
  final String status;

  /// Who made the offer. Only sent to the job's client, who is the only one
  /// entitled to see other people's offers.
  final Participant? provider;

  bool get isLive => status == 'PENDING';
}
