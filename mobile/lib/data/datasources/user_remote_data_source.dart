import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/user_model.dart';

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
      throw Exception(extractErrorDetail(response));
    }
    return UserModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
