class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String fullName;

  /// Raw backend value ("CLIENT" or "PROVIDER") — kept as a String rather
  /// than a Dart enum, mirroring how [Job.status]/[Bid.status] are handled.
  final String role;

  /// The picture the other party sees in a chat header. Null when unset.
  final String? avatarUrl;

  bool get isProvider => role == 'PROVIDER';
}
