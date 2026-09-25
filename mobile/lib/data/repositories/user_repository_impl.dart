import 'package:sahayog_mobile/data/datasources/user_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/security_question.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/entities/user_stats.dart';
import 'package:sahayog_mobile/domain/repositories/user_repository.dart';

class UserRepositoryImpl implements UserRepository {
  UserRepositoryImpl(this._remoteDataSource);

  final UserRemoteDataSource _remoteDataSource;

  @override
  Future<User> getMe() => _remoteDataSource.fetchMe();

  @override
  Future<User> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false}) =>
      _remoteDataSource.updateMe(
        fullName: fullName,
        avatarUrl: avatarUrl,
        clearAvatar: clearAvatar,
      );

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) =>
      _remoteDataSource.changePassword(currentPassword: currentPassword, newPassword: newPassword);

  @override
  Future<User> uploadAvatar({required List<int> bytes, required String fileName, required String mimeType}) =>
      _remoteDataSource.uploadAvatar(bytes: bytes, fileName: fileName, mimeType: mimeType);

  @override
  Future<UserStats> getMyStats() => _remoteDataSource.fetchStats();

  @override
  Future<void> deleteAccount({String? password}) => _remoteDataSource.deleteAccount(password: password);

  @override
  Future<void> registerDeviceToken({required String token, required String platform}) =>
      _remoteDataSource.registerDeviceToken(token: token, platform: platform);

  @override
  Future<void> unregisterDeviceToken(String token) => _remoteDataSource.unregisterDeviceToken(token);

  @override
  Future<List<SecurityQuestion>> fetchSecurityQuestionCatalog() =>
      _remoteDataSource.fetchSecurityQuestionCatalog();

  @override
  Future<void> setSecurityAnswers(List<({String questionId, String answer})> answers) =>
      _remoteDataSource.setSecurityAnswers(answers);
}
