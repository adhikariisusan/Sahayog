/// Why a request failed, in terms the UI can act on.
///
/// The distinction matters because each kind needs a different response from
/// the user: turn your wifi on, wait and retry, log in again, or report a bug.
/// A single "something went wrong" collapses all four into a dead end.
enum FailureKind {
  /// No route to the server — airplane mode, no signal, DNS failure.
  offline,

  /// The server was reachable but did not answer in time.
  timeout,

  /// The session is gone or was never valid (401/403).
  unauthorized,

  /// The request was understood and rejected (4xx other than auth).
  /// [AppFailure.message] carries the API's own explanation.
  rejected,

  /// The server broke (5xx).
  server,

  /// Anything we could not classify.
  unknown,
}

/// A failure with a message already written for a person to read.
///
/// Data sources throw this instead of a bare [Exception] so the presentation
/// layer never has to parse an exception string, and no raw
/// `SocketException: Failed host lookup...` can reach a screen.
class AppFailure implements Exception {
  const AppFailure(this.kind, this.message, {this.statusCode, this.cause});

  final FailureKind kind;

  /// Safe to render directly. Written in second person, says what to do next.
  final String message;

  final int? statusCode;

  /// The original error, for logging only — never for display.
  final Object? cause;

  const AppFailure.offline([this.cause])
      : kind = FailureKind.offline,
        message = 'No internet connection. Check your network and try again.',
        statusCode = null;

  const AppFailure.timeout([this.cause])
      : kind = FailureKind.timeout,
        message = 'The connection is too slow to finish that. Please try again.',
        statusCode = null;

  const AppFailure.unknown([this.cause])
      : kind = FailureKind.unknown,
        message = 'Something went wrong. Please try again.',
        statusCode = null;

  /// True when retrying the exact same request might succeed unchanged.
  bool get isRetryable =>
      kind == FailureKind.offline || kind == FailureKind.timeout || kind == FailureKind.server;

  /// Only the message — so an accidental string interpolation still prints
  /// something a user could read, rather than a Dart type name.
  @override
  String toString() => message;
}
