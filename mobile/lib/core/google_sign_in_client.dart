import 'package:google_sign_in/google_sign_in.dart';
import 'package:sahayog_mobile/core/app_config.dart';

/// Thin wrapper over the native Google Sign-In SDK — a device capability,
/// not an API call, so (like core/location_access.dart's GPS wrapper) it
/// stays out of the data layer's "API calls only" rule and is invoked from
/// the repository impl instead.
class GoogleSignInClient {
  final GoogleSignIn _signIn = GoogleSignIn.instance;
  bool _initialized = false;

  /// The ID token to send to POST /auth/google, or null if the user
  /// cancelled the account picker.
  Future<String?> signIn() async {
    if (!AppConfig.hasGoogleSignIn) {
      throw StateError('Google sign-in is not configured (missing GOOGLE_WEB_CLIENT_ID).');
    }
    if (!_initialized) {
      await _signIn.initialize(serverClientId: AppConfig.googleWebClientId);
      _initialized = true;
    }
    try {
      final account = await _signIn.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }
}
