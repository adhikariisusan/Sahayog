import 'dart:convert';

/// Decodes a JWT's payload segment without verifying its signature. Only
/// ever used to read a convenience claim (e.g. `role`) for UI purposes —
/// the backend is the actual authority and re-checks everything server
/// side, so an unverified read here is safe.
Map<String, dynamic> decodeJwtPayload(String token) {
  final parts = token.split('.');
  if (parts.length != 3) {
    throw const FormatException('Not a JWT: expected three dot-separated segments');
  }
  final normalized = base64Url.normalize(parts[1]);
  final decoded = utf8.decode(base64Url.decode(normalized));
  return jsonDecode(decoded) as Map<String, dynamic>;
}
