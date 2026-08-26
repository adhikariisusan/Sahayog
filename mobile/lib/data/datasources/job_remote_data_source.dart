import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_model.dart';

/// Talks to the backend `/jobs` API. All network calls live here per the
/// Clean Architecture rule that API access is confined to the data layer.
class JobRemoteDataSource {
  JobRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<JobModel>> fetchJobs({List<String>? categoryIds}) async {
    final token = await _tokenStorage.read();
    final uri = Uri.parse(
      '$_baseUrl/jobs',
    ).replace(queryParameters: categoryIds == null || categoryIds.isEmpty ? null : {'category_id': categoryIds});
    final response = await _client.get(
      uri,
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to load jobs (${response.statusCode})');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => JobModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<JobModel> createJob({
    required String title,
    required String description,
    required String categoryId,
    required String offeredAmount,
  }) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title,
        'description': description,
        'category_id': int.parse(categoryId),
        'offered_amount': offeredAmount,
      }),
    );
    if (response.statusCode != 201) {
      throw Exception(extractErrorDetail(response));
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
