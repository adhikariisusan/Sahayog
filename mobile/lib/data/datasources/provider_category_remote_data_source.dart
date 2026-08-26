import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/category_model.dart';

/// Talks to the backend `/users/me/categories` API — the categories a
/// PROVIDER account offers work in. Only place in the app allowed to make
/// these network calls, per the Clean Architecture rule that API access is
/// confined to the data layer.
class ProviderCategoryRemoteDataSource {
  ProviderCategoryRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<CategoryModel>> fetchMyCategories() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/categories'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => CategoryModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<List<CategoryModel>> updateMyCategories(List<String> categoryIds) async {
    final token = await _tokenStorage.read();
    final response = await _client.put(
      Uri.parse('$_baseUrl/users/me/categories'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'category_ids': categoryIds.map(int.parse).toList()}),
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => CategoryModel.fromJson(json as Map<String, dynamic>)).toList();
  }
}
