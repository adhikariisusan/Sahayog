import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remoteDataSource, this._tokenStorage);

  final AuthRemoteDataSource _remoteDataSource;
  final TokenStorage _tokenStorage;

  @override
  Future<void> register({
    required String email,
    required String fullName,
    required String phoneNumber,
    required String password,
    required String role,
    List<String> categoryIds = const [],
  }) async {
    final token = await _remoteDataSource.register(
      email: email,
      fullName: fullName,
      phoneNumber: phoneNumber,
      password: password,
      role: role,
      categoryIds: categoryIds,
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
}
