import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_attachment_model.dart';

/// Talks to the backend `/jobs/{id}/attachments` API. Only place in the app
/// allowed to make attachment network calls, per the Clean Architecture
/// rule that API access is confined to the data layer.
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
      throwFailure(response);
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => JobAttachmentModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  /// Uploads the actual file bytes as `multipart/form-data`, matching the
  /// backend's real object-storage pipeline (`app/services/storage_service.py`)
  /// — the backend generates the storage key server-side from the bytes it
  /// receives, never from anything the client claims about the file.
  Future<JobAttachmentModel> createAttachment({
    required String jobId,
    required List<int> bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final token = await _tokenStorage.read();
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/jobs/$jobId/attachments'))
      ..headers.addAll({if (token != null) 'Authorization': 'Bearer $token'})
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: fileName, contentType: MediaType.parse(mimeType)),
      );
    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    if (response.statusCode != 201) {
      throwFailure(response, fallbackMessage: 'Unable to attach that photo. Please try again.');
    }
    return JobAttachmentModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
