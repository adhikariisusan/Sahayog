import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_engagement_model.dart';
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

  /// The discovery feed — open jobs the signed-in user could take.
  ///
  /// No category argument is needed for the common case: the backend already
  /// knows which services this provider registered and ranks the feed with
  /// them. `categoryIds` is only for an explicit, user-chosen filter.
  ///
  /// `limit`/`offset` page the (already-ranked) feed — see the backend's
  /// `GET /jobs`. Omitting them gets the backend's own default page.
  Future<List<JobModel>> fetchJobs({List<String>? categoryIds, int? limit, int? offset}) async {
    final token = await _tokenStorage.read();
    final uri = Uri.parse('$_baseUrl/jobs').replace(
      queryParameters: {
        if (categoryIds != null && categoryIds.isNotEmpty) 'category_id': categoryIds,
        if (limit != null) 'limit': limit.toString(),
        if (offset != null) 'offset': offset.toString(),
      },
    );
    final response = await _client.get(
      uri,
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load jobs.');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => JobModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  /// One job's current server-side state — what a screen re-reads before
  /// acting, rather than deciding from a snapshot it was handed several
  /// navigations ago.
  Future<JobModel> fetchJob(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load this job.');
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Every job this provider has acted on, with the stage each is at. Backs
  /// the provider's "My Jobs" section.
  Future<List<JobEngagementModel>> fetchMyEngagements() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/engagements'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load your jobs.');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body
        .map((json) => JobEngagementModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<JobModel>> fetchMyJobs() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/jobs'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load your requests.');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => JobModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<JobModel> createJob({
    required String title,
    required String description,
    required String categoryId,
    required String offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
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
        'latitude': ?latitude,
        'longitude': ?longitude,
        'address': ?address,
        // Posted live in the same request. Creating and publishing used to
        // be two calls, so a failure between them stranded a request the
        // client had already confirmed as an invisible draft.
        'publish': true,
      }),
    );
    if (response.statusCode != 201) {
      throwFailure(response);
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Moves a job from DRAFT to PUBLISHED. Rarely needed now that
  /// [createJob] publishes in one request, but kept — and idempotent
  /// server-side — so a draft can still be posted later.
  Future<JobModel> publishJob(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/transitions'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'target_status': 'PUBLISHED'}),
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// A partial edit — only the fields actually passed are sent, matching the
  /// backend's `JobUpdate` (every field optional).
  Future<JobModel> editJob({
    required String jobId,
    String? description,
    String? offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
  }) async {
    final token = await _tokenStorage.read();
    final response = await _client.patch(
      Uri.parse('$_baseUrl/jobs/$jobId'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'description': ?description,
        'offered_amount': ?offeredAmount,
        'latitude': ?latitude,
        'longitude': ?longitude,
        'address': ?address,
      }),
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<JobModel> cancelJob({required String jobId, String? reason}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/cancel'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'reason': ?reason}),
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// DRAFT-only hard delete. 204 with no body.
  Future<void> deleteJob(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.delete(
      Uri.parse('$_baseUrl/jobs/$jobId'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 204) {
      throwFailure(response);
    }
  }
}
