import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/data/datasources/token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());

/// The underlying transport for `sessionHttpClientProvider` (see
/// auth_providers.dart) — a separate provider purely so tests can swap in
/// a mock client without also overriding (and thus bypassing) the real
/// session-expiry callback that wraps it.
final baseHttpClientProvider = Provider<http.Client>((ref) => http.Client());
