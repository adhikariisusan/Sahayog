import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/app_notification_model.dart';
import 'package:sahayog_mobile/data/models/notification_summary_model.dart';

class NotificationRemoteDataSource {
  NotificationRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<AppNotificationModel>> fetchNotifications() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/notifications'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => AppNotificationModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  /// Everything the app's unread indicators are drawn from, in one call.
  /// Server-side and scoped to the token, so it can never describe the
  /// account that was signed in before.
  Future<NotificationSummaryModel> fetchSummary() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/notifications/summary'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load your updates.');
    }
    return NotificationSummaryModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Marks updates read — for one job, or all of them — and returns the
  /// refreshed summary, so indicators come from the server rather than from
  /// a local guess about what just changed.
  Future<NotificationSummaryModel> markRead({String? jobId, bool all = false}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/notifications/read'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'job_id': ?(jobId == null ? null : int.tryParse(jobId)), 'all': all}),
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return NotificationSummaryModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<AppNotificationModel> markAsRead(String notificationId) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/notifications/$notificationId/read'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return AppNotificationModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
