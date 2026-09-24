/// The public face of another user: who they are and what they look like.
///
/// Deliberately not [User] — a participant is somebody *else*, and carries
/// only what the other party is entitled to see. No email, no phone number;
/// contact details stay behind the backend's contact rules.
class Participant {
  const Participant({
    required this.id,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.ratingAvg,
    this.ratingCount = 0,
    this.jobsCompletedCount = 0,
    this.createdAt,
  });

  final String id;
  final String fullName;

  /// Raw backend value ("CLIENT" or "PROVIDER"), matching how every other
  /// enum-ish field is handled in this codebase.
  final String role;

  /// Null when the person has no picture — the UI shows their initials
  /// rather than a stock silhouette, so an empty avatar still identifies
  /// somebody.
  final String? avatarUrl;

  /// This participant's average rating, if they're a provider who has been
  /// rated at least once — null otherwise (including for a CLIENT, who is
  /// never rated). See `User.rating_avg` on the backend.
  final double? ratingAvg;
  final int ratingCount;

  /// How many jobs this participant has done as the PROVIDER — always 0
  /// for a CLIENT. See `User.jobs_completed_count` on the backend.
  final int jobsCompletedCount;

  /// When this account was created. Null for a handful of local-only
  /// [Participant]s built from the signed-in user's own profile rather
  /// than parsed from a `ParticipantRead` payload (e.g. the avatar editor
  /// on `ProfileScreen`) — those never need a tenure label anyway.
  final DateTime? createdAt;

  bool get isProvider => role == 'PROVIDER';

  /// "No ratings yet" or "★ 4.8 (12)" as plain text — used wherever a
  /// widget wants the rating without also building the star icon itself.
  String get ratingLabel =>
      ratingCount == 0 ? 'No ratings yet' : '$ratingAvg ($ratingCount)';

  String get jobsDoneLabel => jobsCompletedCount == 0
      ? 'No jobs completed yet'
      : '$jobsCompletedCount ${jobsCompletedCount == 1 ? 'job' : 'jobs'} done';

  /// "3 months on Sahayog" — null if [createdAt] isn't known.
  String? get tenureLabel {
    final joined = createdAt;
    if (joined == null) return null;
    final days = DateTime.now().difference(joined).inDays;
    if (days < 30) return 'New on Sahayog';
    final months = days ~/ 30;
    if (months < 12) return '$months ${months == 1 ? 'month' : 'months'} on Sahayog';
    final years = months ~/ 12;
    return '$years ${years == 1 ? 'year' : 'years'} on Sahayog';
  }

  /// One or two letters for the empty-avatar state. Falls back to a neutral
  /// glyph rather than crashing on an empty name.
  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters(2);
    return '${parts.first.characters(1)}${parts.last.characters(1)}';
  }
}

extension on String {
  String characters(int count) {
    final trimmed = trim();
    if (trimmed.isEmpty) return '';
    return trimmed.substring(0, count.clamp(0, trimmed.length)).toUpperCase();
  }
}
