import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/geocode_suggestion_model.dart';

/// Talks to this app's own /geocode/* proxy — never Geoapify directly. The
/// key that can search/reverse-geocode stays server-side (see the backend's
/// app/services/geocoding_service.py); this is the only place mobile ever
/// asks for an address.
class GeocodingRemoteDataSource {
  GeocodingRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<GeocodeSuggestionModel>> search(
    String query, {
    double? nearLatitude,
    double? nearLongitude,
  }) async {
    final token = await _tokenStorage.read();
    final uri = Uri.parse('$_baseUrl/geocode/autocomplete').replace(
      queryParameters: {
        'query': query,
        if (nearLatitude != null) 'near_lat': nearLatitude.toString(),
        if (nearLongitude != null) 'near_lon': nearLongitude.toString(),
      },
    );
    final response = await _client.get(uri, headers: {if (token != null) 'Authorization': 'Bearer $token'});
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to search for that address.');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => GeocodeSuggestionModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<GeocodeSuggestionModel> reverseGeocode({required double latitude, required double longitude}) async {
    final token = await _tokenStorage.read();
    final uri = Uri.parse(
      '$_baseUrl/geocode/reverse',
    ).replace(queryParameters: {'lat': latitude.toString(), 'lon': longitude.toString()});
    final response = await _client.get(uri, headers: {if (token != null) 'Authorization': 'Bearer $token'});
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to look up that location.');
    }
    return GeocodeSuggestionModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
