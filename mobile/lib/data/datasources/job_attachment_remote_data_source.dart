import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_attachment_model.dart';

/// Talks to the backend `/jobs/{id}/attachments` API. Only place in the app
/// allowed to make attachment network calls, per the Clean Architecture
/// rule that API access is confined to the data layer.
///
/// NOTE: this mirrors the backend's current skeleton — there is no real
/// object-storage upload pipeline yet (see the backend's
/// job_attachment_service docstring), so [createAttachment] expects a
/// `storageKey` the caller already has, not raw file bytes.
class JobAttachmentRemoteDataSource {
  JobAttachmentRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<JobAttachmentModel>> fetchAttachments(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId/attachments'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => JobAttachmentModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<JobAttachmentModel> createAttachment({
    required String jobId,
    required String storageKey,
    required String originalFileName,
    required String mimeType,
    required int fileSizeBytes,
  }) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/attachments'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'storage_key': storageKey,
        'original_file_name': originalFileName,
        'mime_type': mimeType,
        'file_size_bytes': fileSizeBytes,
      }),
    );
    if (response.statusCode != 201) {
      throw Exception(extractErrorDetail(response));
    }
    return JobAttachmentModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
