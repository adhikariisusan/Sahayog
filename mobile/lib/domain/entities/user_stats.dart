/// A role-shaped activity summary for the signed-in user's own profile —
/// mirrors the backend's `UserStatsRead`. Fields that don't apply to the
/// caller's role stay at their zero/null default rather than being split
/// into two types, matching how [User]'s own provider-only fields work.
class UserStats {
  const UserStats({
    required this.role,
    this.jobsBidCount = 0,
    this.jobsAcceptedCount = 0,
    this.jobsCompletedCount = 0,
    this.ratingAvg,
    this.ratingCount = 0,
    this.jobsPostedCount = 0,
    this.jobsClosedCount = 0,
    this.activeRequestsCount = 0,
  });

  final String role;

  // Provider-only.
  final int jobsBidCount;
  final int jobsAcceptedCount;
  final int jobsCompletedCount;
  final double? ratingAvg;
  final int ratingCount;

  // Client-only.
  final int jobsPostedCount;
  final int jobsClosedCount;
  final int activeRequestsCount;

  bool get isProvider => role == 'PROVIDER';
}
