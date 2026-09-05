import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sahayog_mobile/domain/failures/app_failure.dart';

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

/// Turns a non-2xx response into a typed [AppFailure].
///
/// [fallbackMessage] is what the user sees when the server didn't supply a
/// usable `detail` — pass something specific to the call ("Unable to load
/// jobs."), since the generic version reads like a shrug.
AppFailure failureFor(http.Response response, {String? fallbackMessage}) {
  final status = response.statusCode;
  final detail = extractErrorDetail(response);
  // A body that only echoes the status code tells the user nothing.
  final hasUsableDetail = !detail.startsWith('Request failed (');

  if (status == 401 || status == 403) {
    return AppFailure(
      FailureKind.unauthorized,
      hasUsableDetail ? detail : 'Your session has expired. Please log in again.',
      statusCode: status,
    );
  }
  if (status >= 500) {
    return AppFailure(
      FailureKind.server,
      'Sahayog is having trouble right now. Please try again in a moment.',
      statusCode: status,
    );
  }
  return AppFailure(
    FailureKind.rejected,
    hasUsableDetail ? detail : (fallbackMessage ?? 'That request could not be completed.'),
    statusCode: status,
  );
}

/// Shorthand for the overwhelmingly common `if (bad) throw` line in the
/// remote data sources.
Never throwFailure(http.Response response, {String? fallbackMessage}) {
  throw failureFor(response, fallbackMessage: fallbackMessage);
}
