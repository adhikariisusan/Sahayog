import 'package:sahayog_mobile/domain/entities/security_question.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';

abstract class UserRepository {
  Future<User> getMe();

  Future<User> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false});

  /// The fixed catalog to pick from when setting up (or changing) account
  /// recovery — see [setSecurityAnswers]. No auth required by the backend,
  /// but only ever shown from the signed-in Profile screen.
  Future<List<SecurityQuestion>> fetchSecurityQuestionCatalog();

  /// Sets, or replaces, the two security-question answers this account
  /// recovers with. Entirely optional — an account that never calls this
  /// simply has no self-serve recovery via security questions (the
  /// emailed-code path is the alternative).
  Future<void> setSecurityAnswers(List<({String questionId, String answer})> answers);
}
