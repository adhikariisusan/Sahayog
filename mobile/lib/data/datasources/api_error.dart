import 'dart:convert';

import 'package:http/http.dart' as http;

/// Pulls FastAPI's `{"detail": "..."}` out of an error response, falling
/// back to a generic message if the body isn't JSON shaped that way.
String extractErrorDetail(http.Response response) {
  try {
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return decoded['detail']?.toString() ?? 'Request failed (${response.statusCode})';
  } catch (_) {
    return 'Request failed (${response.statusCode})';
  }
}
