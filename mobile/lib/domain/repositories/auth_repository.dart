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
}
