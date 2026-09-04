import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/api_error.dart';
import 'package:sahayog_mobile/data/datasources/resilient_http_client.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

void main() {
  group('ResilientHttpClient', () {
    test('a stalled request fails with a timeout instead of hanging forever', () async {
      // The pre-fix behaviour: this future never completed, so the loading
      // skeleton shimmered indefinitely with no way for the user to recover.
      final stalled = MockClient((request) => Completer<http.Response>().future);
      final client = ResilientHttpClient(stalled, timeout: const Duration(milliseconds: 50), maxRetries: 0);

      await expectLater(
        client.get(Uri.parse('http://example.com/jobs')),
        throwsA(isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.timeout)),
      );
    });

    test('a dead network surfaces as an offline failure, not a SocketException', () async {
      final offline = MockClient((request) => throw const SocketException('Failed host lookup'));
      final client = ResilientHttpClient(offline, maxRetries: 0);

      await expectLater(
        client.get(Uri.parse('http://example.com/jobs')),
        throwsA(isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.offline)),
      );
    });

    test('retries a GET, and stops once it succeeds', () async {
      var attempts = 0;
      final flaky = MockClient((request) async {
        attempts++;
        if (attempts < 3) throw const SocketException('flaky');
        return http.Response('{"ok":true}', 200);
      });
      final client = ResilientHttpClient(flaky, retryBackoff: Duration.zero);

      final response = await client.get(Uri.parse('http://example.com/jobs'));

      expect(response.statusCode, 200);
      expect(attempts, 3);
    });

    test('never retries a POST — accepting a job twice is worse than an error', () async {
      var attempts = 0;
      final flaky = MockClient((request) async {
        attempts++;
        throw const SocketException('flaky');
      });
      final client = ResilientHttpClient(flaky, retryBackoff: Duration.zero);

      await expectLater(client.post(Uri.parse('http://example.com/bids')), throwsA(isA<AppFailure>()));
      expect(attempts, 1);
    });

    test('does not retry a rejection the server already considered', () async {
      var attempts = 0;
      final rejecting = MockClient((request) async {
        attempts++;
        return http.Response('{"detail":"Job already taken"}', 409);
      });
      final client = ResilientHttpClient(rejecting, retryBackoff: Duration.zero);

      final response = await client.get(Uri.parse('http://example.com/jobs'));

      expect(response.statusCode, 409);
      expect(attempts, 1, reason: 'a 409 is an answer, not a transport failure');
    });
  });

  group('failureFor', () {
    test('keeps the API detail for a rejection', () {
      final failure = failureFor(http.Response('{"detail":"Incorrect email or password"}', 401));
      expect(failure.kind, FailureKind.unauthorized);
      expect(failure.message, 'Incorrect email or password');
    });

    test('never leaks a 5xx body to the user', () {
      final failure = failureFor(http.Response('<html>Internal Server Error</html>', 500));
      expect(failure.kind, FailureKind.server);
      expect(failure.message, isNot(contains('html')));
    });

    test('falls back to the caller message when the body has no detail', () {
      final failure = failureFor(http.Response('', 400), fallbackMessage: 'Unable to load jobs.');
      expect(failure.message, 'Unable to load jobs.');
    });
  });

  group('SahayogErrorState.forError', () {
    Future<void> pump(WidgetTester tester, Object? error) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SahayogErrorState.forError(error, fallback: 'Unable to load jobs.'),
            ),
          ),
        );

    testWidgets('offline gets its own headline, not a generic one', (tester) async {
      await pump(tester, const AppFailure.offline());
      expect(find.text('No internet connection'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
    });

    testWidgets('a server fault tells the user it is not their fault', (tester) async {
      await pump(tester, const AppFailure(FailureKind.server, 'x'));
      expect(find.textContaining('on our side'), findsOneWidget);
    });

    testWidgets('an untyped error falls back without exposing its text', (tester) async {
      await pump(tester, StateError('null check operator on a null value'));
      expect(find.text('Unable to load jobs.'), findsOneWidget);
      expect(find.textContaining('null check'), findsNothing);
    });
  });
}
