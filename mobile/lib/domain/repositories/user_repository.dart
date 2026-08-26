import 'package:sahayog_mobile/domain/entities/user.dart';

abstract class UserRepository {
  Future<User> getMe();
}
