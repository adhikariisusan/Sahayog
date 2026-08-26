import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';

class ContactRemoteDataSource {
  ContactRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<String> fetchContact(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId/contact'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return decoded['phone_number'] as String;
  }
}
