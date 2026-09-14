import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/disputed_job_model.dart';

/// Talks to the backend's admin-only dispute-resolution routes
/// (GET /admin/disputed-jobs, POST /jobs/{id}/disputes/resolve). The
/// backend independently checks `current_user.is_admin` on every call
/// here and returns a real 403 for anyone else — this data source does
/// not gate access itself.
class AdminRemoteDataSource {
  AdminRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<DisputedJobModel>> fetchDisputedJobs() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/admin/disputed-jobs'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load disputed jobs.');
    }
    final decoded = jsonDecode(response.body) as List<dynamic>;
    return decoded.map((e) => DisputedJobModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> resolveDispute(String jobId, {required String outcome, required String note}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/disputes/resolve'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'outcome': outcome, 'note': note}),
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to resolve this dispute.');
    }
  }
}
