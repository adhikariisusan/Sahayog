import 'package:sahayog_mobile/domain/entities/user.dart';

abstract class UserRepository {
  Future<User> getMe();

  Future<User> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false});
}
