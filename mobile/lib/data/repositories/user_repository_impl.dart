import 'package:sahayog_mobile/data/datasources/user_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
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
}
