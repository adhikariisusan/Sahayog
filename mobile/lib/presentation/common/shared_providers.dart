import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/data/datasources/resilient_http_client.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());

/// The underlying transport for `sessionHttpClientProvider` (see
/// auth_providers.dart) — a separate provider purely so tests can swap in
/// a mock client without also overriding (and thus bypassing) the real
/// session-expiry callback that wraps it.
///
/// Wrapped in [ResilientHttpClient] so every request in the app has a
/// deadline and safe requests retry, without any data source knowing about
/// it. Tests that override this provider deliberately bypass that — they
/// want their mock's response verbatim, not a retried one.
final baseHttpClientProvider = Provider<http.Client>((ref) {
  final client = ResilientHttpClient(http.Client());
  ref.onDispose(client.close);
  return client;
});
