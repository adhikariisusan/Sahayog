import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/jwt_payload.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/entities/user_role.dart';
import 'package:sahayog_mobile/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remoteDataSource, this._tokenStorage);

  final AuthRemoteDataSource _remoteDataSource;
  final TokenStorage _tokenStorage;

  @override
  Future<void> register({
    required String email,
    required String fullName,
    required String password,
    required UserRole role,
  }) async {
    final token = await _remoteDataSource.register(
      email: email,
      fullName: fullName,
      password: password,
      role: role,
    );
    await _tokenStorage.save(token);
  }

  @override
  Future<void> login({required String email, required String password}) async {
    final token = await _remoteDataSource.login(email: email, password: password);
    await _tokenStorage.save(token);
  }

  @override
  Future<void> logout() => _tokenStorage.clear();

  @override
  Future<bool> isLoggedIn() async => (await _tokenStorage.read()) != null;

  @override
  Future<UserRole?> currentRole() async {
    final token = await _tokenStorage.read();
    if (token == null) return null;
    try {
      final payload = decodeJwtPayload(token);
      return UserRole.fromWireValue(payload['role'] as String?);
    } on FormatException {
      return null;
    }
  }
}
