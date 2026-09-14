import 'package:sahayog_mobile/domain/entities/participant.dart';

/// A job an admin needs to look at — always DISPUTED, since that's the
/// only status `GET /admin/disputed-jobs` ever returns.
///
/// Deliberately separate from [Job] rather than reusing it: the admin
/// screen only needs a handful of read-only fields, and [Job] already
/// carries settlement-flow fields this screen has no use for.
class DisputedJob {
  const DisputedJob({
    required this.id,
    required this.title,
    required this.description,
    required this.offeredAmount,
    this.agreedAmount,
    this.client,
    this.acceptedProvider,
    this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final String offeredAmount;
  final String? agreedAmount;

  /// The price to show: what was agreed if anything was, else what was
  /// asked. Same rule as [Job.effectiveAmount].
  String get effectiveAmount => agreedAmount ?? offeredAmount;

  final Participant? client;
  final Participant? acceptedProvider;
  final DateTime? createdAt;
}
