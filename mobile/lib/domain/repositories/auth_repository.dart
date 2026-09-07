abstract class AuthRepository {
  Future<void> register({
    required String email,
    required String fullName,
    required String phoneNumber,
    required String password,
    required String role,
    List<String> categoryIds,
  });

  Future<void> login({required String email, required String password});

  Future<void> logout();

  Future<bool> isLoggedIn();
}
