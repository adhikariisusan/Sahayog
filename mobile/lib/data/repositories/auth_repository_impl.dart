import 'package:sahayog_mobile/core/google_sign_in_client.dart';
import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remoteDataSource, this._tokenStorage, this._googleSignInClient);

  final AuthRemoteDataSource _remoteDataSource;
  final TokenStorage _tokenStorage;
  final GoogleSignInClient _googleSignInClient;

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
  Future<GoogleSignInOutcome> signInWithGoogle() async {
    final idToken = await _googleSignInClient.signIn();
    if (idToken == null) return GoogleSignInCancelled();

    final result = await _remoteDataSource.googleSignIn(idToken);
    if (!result.needsRegistration) {
      await _tokenStorage.save(result.accessToken!);
      return GoogleSignInSuccess();
    }
    return GoogleSignInNeedsRegistration(signupToken: result.signupToken!, fullName: result.fullName!);
  }

  @override
  Future<void> completeGoogleRegistration({
    required String signupToken,
    required String phoneNumber,
    required String role,
  }) async {
    final token = await _remoteDataSource.completeGoogleRegistration(
      signupToken: signupToken,
      phoneNumber: phoneNumber,
      role: role,
    );
    await _tokenStorage.save(token);
  }

  @override
  Future<void> logout() => _tokenStorage.clear();

  @override
  Future<bool> isLoggedIn() async => (await _tokenStorage.read()) != null;
}
