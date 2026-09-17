import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';

/// Talks to the backend `/register` and `/login` endpoints. Only place in
/// the app allowed to make auth network calls, per the Clean Architecture
/// rule that API access is confined to the data layer.
class AuthRemoteDataSource {
  AuthRemoteDataSource({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  Future<String> register({
    required String email,
    required String fullName,
    required String phoneNumber,
    required String password,
    required String role,
    List<String> categoryIds = const [],
  }) {
    return _postForToken('/register', {
      'email': email,
      'full_name': fullName,
      'phone_number': phoneNumber,
      'password': password,
      'role': role,
      // A provider's services, registered as part of signing up, so their
      // very first job feed is already ranked for their trade instead of
      // demanding they go and pick a category before anything useful shows.
      'category_ids': categoryIds.map(int.parse).toList(),
    });
  }

  Future<String> login({required String email, required String password}) {
    return _postForToken('/login', {'email': email, 'password': password});
  }

  /// Either an existing account's token, or a signup_token + the Google
  /// account's name for a brand-new one — see GoogleAuthResult.
  Future<GoogleAuthResult> googleSignIn(String idToken) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/auth/google'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id_token': idToken}),
    );
    if (response.statusCode >= 400) throwFailure(response);

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return GoogleAuthResult(
      needsRegistration: decoded['needs_registration'] as bool,
      accessToken: decoded['access_token'] as String?,
      signupToken: decoded['signup_token'] as String?,
      fullName: decoded['full_name'] as String?,
    );
  }

  Future<String> completeGoogleRegistration({
    required String signupToken,
    required String phoneNumber,
    required String role,
  }) {
    return _postForToken('/auth/google/complete-registration', {
      'signup_token': signupToken,
      'phone_number': phoneNumber,
      'role': role,
    });
  }

  Future<String> _postForToken(String path, Map<String, dynamic> body) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl$path'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode >= 400) {
      throwFailure(response);
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return decoded['access_token'] as String;
  }
}

/// Raw shape of POST /auth/google's response — see
/// backend/app/schemas.py's GoogleSignInResponse.
class GoogleAuthResult {
  GoogleAuthResult({required this.needsRegistration, this.accessToken, this.signupToken, this.fullName});

  final bool needsRegistration;
  final String? accessToken;
  final String? signupToken;
  final String? fullName;
}
