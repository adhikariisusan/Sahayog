import 'package:sahayog_mobile/domain/entities/user_role.dart';

abstract class AuthRepository {
  Future<void> register({
    required String email,
    required String fullName,
    required String password,
    required UserRole role,
  });

  Future<void> login({required String email, required String password});

  Future<void> logout();

  Future<bool> isLoggedIn();

  /// The logged-in user's role, read from the stored token. Null if logged
  /// out, or if the token can't be read as a role-bearing JWT — callers
  /// should treat that the same as "unknown," not surface it as an error.
  Future<UserRole?> currentRole();
}
