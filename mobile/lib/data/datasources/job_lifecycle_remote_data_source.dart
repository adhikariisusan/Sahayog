import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_model.dart';

/// Talks to the backend's provider-side job lifecycle actions
/// (POST /jobs/{id}/start, POST /jobs/{id}/complete) — deliberately
/// separate from the client-only POST /jobs/{id}/transitions, since only
/// the accepted provider may call these (see the backend's
/// _get_accepted_provider_job_or_403).
class JobLifecycleRemoteDataSource {
  JobLifecycleRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<JobModel> startWork(String jobId) => _post('/jobs/$jobId/start');

  Future<JobModel> completeWork(String jobId) => _post('/jobs/$jobId/complete');

  Future<JobModel> _post(String path) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl$path'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
