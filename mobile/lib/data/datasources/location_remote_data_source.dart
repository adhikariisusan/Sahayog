import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_route_model.dart';

class LocationRemoteDataSource {
  LocationRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<void> updateMyLocation({required double latitude, required double longitude}) async {
    final token = await _tokenStorage.read();
    final response = await _client.put(
      Uri.parse('$_baseUrl/users/me/location'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
  }

  Future<JobRouteModel> fetchRoute(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId/route'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return JobRouteModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
