import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/bid_model.dart';

/// Talks to the backend `/jobs/{id}/bids` endpoint. Only place in the app
/// allowed to make bid network calls, per the Clean Architecture rule that
/// API access is confined to the data layer.
class BidRemoteDataSource {
  BidRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<BidModel> submitBid({required String jobId, required String amount}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/bids'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'amount': amount}),
    );
    if (response.statusCode != 201) {
      throw Exception(extractErrorDetail(response));
    }
    return BidModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<BidModel>> fetchJobBids(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId/bids'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to load offers (${response.statusCode})');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => BidModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<List<BidModel>> fetchMyBids() async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me/bids'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to load your offers (${response.statusCode})');
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => BidModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  /// A provider agreeing to the job's `offered_amount` directly, without
  /// submitting a counter-offer first.
  Future<BidModel> acceptOffer(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/bids/accept-offer'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 201) {
      throw Exception(extractErrorDetail(response));
    }
    return BidModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<BidModel> acceptBid({required String jobId, required String bidId}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/bids/$bidId/accept'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return BidModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<BidModel> rejectBid({required String jobId, required String bidId}) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/bids/$bidId/reject'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return BidModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
