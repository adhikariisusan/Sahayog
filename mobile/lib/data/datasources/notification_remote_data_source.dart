import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/app_notification_model.dart';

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
      throw Exception(extractErrorDetail(response));
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => AppNotificationModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<AppNotificationModel> markAsRead(String notificationId) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/notifications/$notificationId/read'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return AppNotificationModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
