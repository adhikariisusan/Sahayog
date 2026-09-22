import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/core/app_config.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/data/models/job_model.dart';
import 'package:sahayog_mobile/data/models/job_payment_model.dart';

/// Talks to the backend's provider-side job lifecycle actions
/// (POST /jobs/{id}/start, POST /jobs/{id}/complete) — deliberately
/// separate from the client-only POST /jobs/{id}/transitions, since only
/// the accepted provider may call these (see the backend's
/// _get_accepted_provider_job_or_403).
class JobLifecycleRemoteDataSource {
  JobLifecycleRemoteDataSource({http.Client? client, String? baseUrl, required this._tokenStorage})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final TokenStorage _tokenStorage;

  Future<JobModel> startWork(String jobId) => _post('/jobs/$jobId/start');

  /// Marks the WORK finished. Does not close the job — the provider still
  /// has to be paid (see [confirmPaymentReceived]).
  Future<JobModel> completeWork(String jobId) => _post('/jobs/$jobId/complete');

  /// The provider confirming they were paid, which is what closes the job.
  ///
  /// 201 the first time and 200 on any repeat, because the backend keeps one
  /// payment row per job — a double tap or a retry can never record a second
  /// payment.
  Future<JobPaymentModel> confirmPaymentReceived(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/payments/confirm'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 201 && response.statusCode != 200) {
      throwFailure(response);
    }
    return JobPaymentModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// The client confirming they received the work and paid for it — their
  /// half of the Dual-Handshake settlement. Same idempotency shape as
  /// [confirmPaymentReceived]: 201 the first time, 200 on any repeat.
  Future<JobPaymentModel> confirmJobDone(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/payments/confirm-job-done'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 201 && response.statusCode != 200) {
      throwFailure(response);
    }
    return JobPaymentModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Either party flagging that the other side's confirmation doesn't match
  /// what actually happened. Moves the job to DISPUTED.
  Future<JobModel> raiseDispute(String jobId) => _post('/jobs/$jobId/disputes');

  /// The client's one-time 1-5 star rating of the provider, once the job is
  /// CLOSED. 201 the first time; the backend rejects a second rating on the
  /// same job with a 400, surfaced like any other failure.
  Future<void> rateProvider(String jobId, int stars) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl/jobs/$jobId/ratings'),
      headers: {
        if (token != null) 'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'stars': stars}),
    );
    if (response.statusCode != 201) {
      throwFailure(response);
    }
  }

  /// The payment record for a job, or null if payment hasn't been confirmed.
  Future<JobPaymentModel?> fetchPayment(String jobId) async {
    final token = await _tokenStorage.read();
    final response = await _client.get(
      Uri.parse('$_baseUrl/jobs/$jobId/payment'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return JobPaymentModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<JobModel> _post(String path) async {
    final token = await _tokenStorage.read();
    final response = await _client.post(
      Uri.parse('$_baseUrl$path'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throwFailure(response);
    }
    return JobModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
