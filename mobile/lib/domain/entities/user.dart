class User {
  const User({required this.id, required this.email, required this.fullName, required this.role});

  final String id;
  final String email;
  final String fullName;

  /// Raw backend value ("CLIENT" or "PROVIDER") — kept as a String rather
  /// than a Dart enum, mirroring how [Job.status]/[Bid.status] are handled.
  final String role;

  bool get isProvider => role == 'PROVIDER';
}
