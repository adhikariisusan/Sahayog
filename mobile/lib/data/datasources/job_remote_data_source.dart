import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/data/models/job_model.dart';

/// Talks to the backend `/jobs` API. All network calls live here per the
/// Clean Architecture rule that API access is confined to the data layer.
class JobRemoteDataSource {
  JobRemoteDataSource({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      // ponytail: hardcoded dev URL, Android emulator needs 10.0.2.2 instead
      // of localhost. Upgrade path: --dart-define once there's more than
      // one environment to point at.
      _baseUrl = baseUrl ?? 'http://localhost:8000';

  final http.Client _client;
  final String _baseUrl;

  Future<List<JobModel>> fetchJobs() async {
    final response = await _client.get(Uri.parse('$_baseUrl/jobs'));
    if (response.statusCode != 200) {
      throw Exception('Failed to load jobs (${response.statusCode})');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => JobModel.fromJson(json as Map<String, dynamic>)).toList();
  }
}
