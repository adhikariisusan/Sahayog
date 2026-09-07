import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/domain/failures/app_failure.dart';

/// Gives every request a deadline, retries safe ones, and converts transport
/// errors into a typed [AppFailure].
///
/// Wrapping at the [http.Client] level means all 14 remote data sources get
/// this without changing any of them: they already accept an injected client.
///
/// Without a deadline a stalled mobile connection never completes the future,
/// so a loading skeleton shimmers indefinitely with no error and no way for
/// the user to recover — the failure mode this class exists to prevent.
class ResilientHttpClient extends http.BaseClient {
  ResilientHttpClient(
    this._inner, {
    this.timeout = const Duration(seconds: 15),
    this.maxRetries = 2,
    this.retryBackoff = const Duration(milliseconds: 400),
  });

  final http.Client _inner;

  /// Covers the whole exchange — connect, headers *and* body — not just the
  /// point at which the first byte arrives.
  final Duration timeout;

  /// Extra attempts after the first, for retry-safe requests only.
  final int maxRetries;

  final Duration retryBackoff;

  /// Methods that can be repeated without changing server state.
  ///
  /// The backend now makes the job actions idempotent in their own right — a
  /// repeated accept, offer or payment confirmation resolves to the same
  /// record — so a retried POST would no longer double-book anything. This
  /// still doesn't retry them: when a write times out, telling the user
  /// plainly is better than silently trying again and leaving them unsure
  /// what happened. The backend guarantees exist for the taps and retries we
  /// don't control, not as a licence to retry here.
  static const _idempotentMethods = {'GET', 'HEAD'};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final canRetry = _idempotentMethods.contains(request.method.toUpperCase());
    final attempts = canRetry ? maxRetries + 1 : 1;

    Object? lastError;
    for (var attempt = 0; attempt < attempts; attempt++) {
      if (attempt > 0) {
        // Linear backoff: with at most two retries an exponential curve buys
        // nothing, and keeping the total under a second matters more here.
        await Future<void>.delayed(retryBackoff * attempt);
      }
      try {
        return await _sendOnce(canRetry ? _copy(request) : request);
      } on AppFailure catch (failure) {
        // A rejection is the server's considered answer; repeating it just
        // wastes the user's data allowance.
        if (!failure.isRetryable) rethrow;
        lastError = failure;
      }
    }
    throw lastError! as AppFailure;
  }

  Future<http.StreamedResponse> _sendOnce(http.BaseRequest request) async {
    try {
      final response = await _inner.send(request).timeout(timeout);

      // Buffer the body inside the deadline. `send` alone only covers the
      // headers, so a server that sends a status line and then stalls would
      // otherwise hang forever while the data source awaits the body.
      final bytes = await response.stream.toBytes().timeout(timeout);

      return http.StreamedResponse(
        Stream.value(bytes),
        response.statusCode,
        contentLength: bytes.length,
        request: response.request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase,
      );
    } on TimeoutException catch (error) {
      throw AppFailure.timeout(error);
    } on SocketException catch (error) {
      throw AppFailure.offline(error);
    } on http.ClientException catch (error) {
      // The http package wraps most connection failures in this, including
      // DNS failure on web where SocketException never surfaces.
      throw AppFailure.offline(error);
    } on HandshakeException catch (error) {
      throw AppFailure.offline(error);
    }
  }

  /// A finalized [http.BaseRequest] cannot be sent twice, so each retry needs
  /// a fresh one. Only ever called for bodyless idempotent methods.
  http.BaseRequest _copy(http.BaseRequest request) {
    return http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection;
  }

  @override
  void close() => _inner.close();
}
