import 'dart:async';

import 'package:http/http.dart' as http;

/// Wraps an [http.Client] so a 401 from any request is detected in one
/// place instead of being checked separately in every remote data source.
/// Calls [onUnauthorized] once per 401 (fire-and-forget) — the caller still
/// gets the original response back and reports the failure exactly as it
/// would without this wrapper; this only adds the side effect of reacting
/// to session expiry (clearing the stored token, routing back to login).
class SessionAwareHttpClient extends http.BaseClient {
  SessionAwareHttpClient(this._inner, this.onUnauthorized);

  final http.Client _inner;
  final FutureOr<void> Function() onUnauthorized;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (response.statusCode == 401) {
      unawaited(Future.sync(onUnauthorized));
    }
    return response;
  }

  @override
  void close() => _inner.close();
}
