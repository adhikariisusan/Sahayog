import 'package:sahayog_mobile/domain/entities/security_question.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/entities/user_stats.dart';

abstract class UserRepository {
  Future<User> getMe();

  Future<User> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false});

  /// Requires the current password — unlike the forgot-password flow, which
  /// exists precisely for someone who no longer has it.
  Future<void> changePassword({required String currentPassword, required String newPassword});

  /// Uploads the actual image bytes, replacing whatever picture was set
  /// before. Returns the updated profile so the new `avatarUrl` is
  /// immediately available without a second round trip.
  Future<User> uploadAvatar({required List<int> bytes, required String fileName, required String mimeType});

  /// A role-shaped activity summary for the caller's own profile.
  Future<UserStats> getMyStats();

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
