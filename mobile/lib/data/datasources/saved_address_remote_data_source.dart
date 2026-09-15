import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/saved_address_model.dart';

class SavedAddressRemoteDataSource {
  SavedAddressRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<List<SavedAddressModel>> fetchAddresses() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/addresses'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response, fallbackMessage: 'Unable to load your saved addresses.');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => SavedAddressModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<SavedAddressModel> createAddress({
    required String label,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/users/me/addresses'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'label': label, 'address': address, 'latitude': latitude, 'longitude': longitude}),
    );
    if (response.statusCode != 201) {
      throwFailure(response, fallbackMessage: 'Unable to save that address.');
    }
    return SavedAddressModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> deleteAddress(String addressId) async {
    final token = await _tokenStorage.read();
    final response = await _client.delete(
      Uri.parse('$_baseUrl/users/me/addresses/$addressId'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 204) {
      throwFailure(response, fallbackMessage: 'Unable to delete that address.');
    }
  }
}
