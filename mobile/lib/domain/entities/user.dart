class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.isAdmin = false,
  });

  final String id;
  final String email;
  final String fullName;

  /// Raw backend value ("CLIENT" or "PROVIDER") — kept as a String rather
  /// than a Dart enum, mirroring how [Job.status]/[Bid.status] are handled.
  final String role;

  /// The picture the other party sees in a chat header. Null when unset.
  final String? avatarUrl;

  /// A UI hint for showing admin-only screens — the backend independently
  /// checks this on every admin route, so this flag alone never grants
  /// access, only decides whether to show the entry point.
  final bool isAdmin;

  bool get isProvider => role == 'PROVIDER';
}
