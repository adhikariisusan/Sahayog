import 'package:sahayog_mobile/domain/entities/security_question.dart';

/// Result of [AuthRepository.signInWithGoogle]. Role is permanent once set
/// (no field for it in profile-update endpoints), so a brand-new Google
/// user still needs [GoogleSignInNeedsRegistration]'s one extra step to
/// pick CLIENT/PROVIDER + a phone number, same as email signup requires.
sealed class GoogleSignInOutcome {}

/// An existing account was found and logged in directly — nothing further
/// to do, same as a normal login.
class GoogleSignInSuccess extends GoogleSignInOutcome {}

/// The user cancelled the native account picker.
class GoogleSignInCancelled extends GoogleSignInOutcome {}

/// No account exists for this Google identity yet. [signupToken] proves to
/// the backend that Google already verified [fullName]'s email; pass it to
/// [AuthRepository.completeGoogleRegistration] along with a phone number and
/// role to actually create the account.
class GoogleSignInNeedsRegistration extends GoogleSignInOutcome {
  GoogleSignInNeedsRegistration({required this.signupToken, required this.fullName});

  final String signupToken;
  final String fullName;
}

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

  Future<GoogleSignInOutcome> signInWithGoogle();

  Future<void> completeGoogleRegistration({
    required String signupToken,
    required String phoneNumber,
    required String role,
  });

  Future<void> logout();

  Future<bool> isLoggedIn();

  /// Emails a 6-digit reset code, if the address has a real password-based
  /// account — deliberately looks the same whether it does or not (see the
  /// backend's password_reset_service.request_reset), so this never throws
  /// just because the email isn't registered.
  Future<void> requestPasswordReset(String email);

  /// Redeems the emailed code, sets [newPassword], and logs the account in
  /// — same as [login], so resetting a password doesn't need a second round
  /// trip just to end up signed in.
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  });

  /// The two questions this account recovers with. Throws (404 at the
  /// route) if there's no such account, or it never set security
  /// questions up — see the backend's questions_for_reset docstring for
  /// why this path can't hide account existence the way the emailed-code
  /// one does.
  Future<List<SecurityQuestion>> startSecurityQuestionReset(String email);

  /// Redeems both answers and logs the account in — same idea as
  /// [confirmPasswordReset], just a different way of proving it's you.
  Future<void> confirmSecurityQuestionReset({
    required String email,
    required List<({String questionId, String answer})> answers,
    required String newPassword,
  });
}
