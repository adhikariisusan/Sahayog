class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phoneNumber,
    required this.role,
    required this.createdAt,
    this.avatarUrl,
    this.isAdmin = false,
    this.ratingAvg,
    this.ratingCount = 0,
    this.jobsCompletedCount = 0,
  });

  final String id;
  final String email;
  final String fullName;

  /// Visible here because this is always the account's OWN owner reading
  /// it back — never returned for anyone else (see `ParticipantRead` on the
  /// backend, which deliberately excludes it).
  final String phoneNumber;

  /// Raw backend value ("CLIENT" or "PROVIDER") — kept as a String rather
  /// than a Dart enum, mirroring how [Job.status]/[Bid.status] are handled.
  final String role;

  final DateTime createdAt;

  /// The picture the other party sees in a chat header. Null when unset.
  final String? avatarUrl;

  /// A UI hint for showing admin-only screens — the backend independently
  /// checks this on every admin route, so this flag alone never grants
  /// access, only decides whether to show the entry point.
  final bool isAdmin;

  /// Only ever non-null/non-zero for a PROVIDER — nothing rates a CLIENT.
  final double? ratingAvg;
  final int ratingCount;

  /// Only ever non-zero for a PROVIDER.
  final int jobsCompletedCount;

  bool get isProvider => role == 'PROVIDER';
}
