import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/coin_transaction_model.dart';
import 'package:sahayog_mobile/data/models/coin_wallet_model.dart';
import 'package:sahayog_mobile/data/models/reward_model.dart';

class RewardRemoteDataSource {
  RewardRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<Map<String, String>> _authHeaders() async {
    final token = await _tokenStorage.read();
    return {if (token != null) 'Authorization': 'Bearer $token'};
  }

  Future<CoinWalletModel> fetchWallet() async {
    final response = await _client.get(Uri.parse('$_baseUrl/wallet'), headers: await _authHeaders());
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return CoinWalletModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<CoinTransactionModel>> fetchTransactions() async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/wallet/transactions'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => CoinTransactionModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<List<RewardModel>> fetchRewards() async {
    final response = await _client.get(Uri.parse('$_baseUrl/rewards'), headers: await _authHeaders());
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    final body = jsonDecode(response.body) as List<dynamic>;
    return body.map((json) => RewardModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<CoinTransactionModel> redeem(String rewardId) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/rewards/$rewardId/redeem'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      throw Exception(extractErrorDetail(response));
    }
    return CoinTransactionModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
