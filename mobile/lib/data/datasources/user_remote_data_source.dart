import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/security_question_model.dart';
import 'package:sahayog_mobile/data/models/user_model.dart';
import 'package:sahayog_mobile/data/models/user_stats_model.dart';

/// Talks to the backend `/users/me` API. Only place in the app allowed to
/// make this network call, per the Clean Architecture rule that API access
/// is confined to the data layer.
class UserRemoteDataSource {
  UserRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<UserModel> fetchMe() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return UserModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Updates the parts of a profile its owner controls. The avatar is what
  /// the other party sees in a chat header, so it lives on the account
  /// rather than being invented per screen.
  Future<UserModel> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false}) async {
    final token = await _tokenStorage.read();
    final response = await _client.patch(
      Uri.parse('$_baseUrl/users/me'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'full_name': ?fullName,
        if (clearAvatar) 'avatar_url': null else 'avatar_url': ?avatarUrl,
      }),
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return UserModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/users/me/change-password'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'current_password': currentPassword, 'new_password': newPassword}),
    );
    if (response.statusCode != 204) {
      throwFailure(response);
    }
  }

  /// Uploads the actual file bytes as `multipart/form-data`, matching the
  /// backend's real object-storage pipeline — same shape as
  /// `JobAttachmentRemoteDataSource.createAttachment`.
  Future<UserModel> uploadAvatar({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final token = await _tokenStorage.read();
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/users/me/avatar'))
      ..headers.addAll({if (token != null) 'Authorization': 'Bearer $token'})
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: fileName, contentType: MediaType.parse(mimeType)),
      );
    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to update your picture. Please try again.');
    }
    return UserModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Irreversible: the backend anonymizes the row and the token stops
  /// working immediately (see account_deletion_service.py). `password` is
  /// null for a Google-only account, which has none to confirm with.
  Future<void> deleteAccount({String? password}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/users/me/delete'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'password': ?password}),
    );
    if (response.statusCode != 204) {
      throwFailure(response);
    }
  }

  Future<void> registerDeviceToken({required String token, required String platform}) async {
    final authToken = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/users/me/device-tokens'),
      headers: {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      },
      body: jsonEncode({'token': token, 'platform': platform}),
    );
    if (response.statusCode != 204) {
      throwFailure(response);
    }
  }

  Future<void> unregisterDeviceToken(String token) async {
    final authToken = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/users/me/device-tokens/unregister'),
      headers: {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      },
      body: jsonEncode({'token': token}),
    );
    if (response.statusCode != 204) {
      throwFailure(response);
    }
  }

  Future<UserStatsModel> fetchStats() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/stats'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return UserStatsModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<SecurityQuestionModel>> fetchSecurityQuestionCatalog() async {
    final response = await _client.get(Uri.parse('$_baseUrl/security-questions'));
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return (jsonDecode(response.body) as List)
        .map((json) => SecurityQuestionModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<void> setSecurityAnswers(List<({String questionId, String answer})> answers) async {
    final token = await _tokenStorage.read();
    final response = await _client.put(
      Uri.parse('$_baseUrl/users/me/security-questions'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'answers': [
          for (final a in answers) {'question_id': int.parse(a.questionId), 'answer': a.answer},
        ],
      }),
    );
    if (response.statusCode != 204) {
      throwFailure(response);
    }
  }
}
