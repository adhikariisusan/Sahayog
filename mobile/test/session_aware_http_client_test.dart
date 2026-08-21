import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/session_aware_http_client.dart';

void main() {
  test('invokes onUnauthorized when the response is 401', () async {
    var wasCalled = false;
    final mockClient = MockClient((request) async => http.Response('', 401));
    final client = SessionAwareHttpClient(mockClient, () async {
      wasCalled = true;
    });

    await client.get(Uri.parse('http://example.com/jobs'));
    await Future<void>.delayed(Duration.zero);

    expect(wasCalled, isTrue);
  });

  test('does not invoke onUnauthorized on a successful response', () async {
    var wasCalled = false;
    final mockClient = MockClient((request) async => http.Response('{}', 200));
    final client = SessionAwareHttpClient(mockClient, () async {
      wasCalled = true;
    });

    final response = await client.get(Uri.parse('http://example.com/jobs'));
    await Future<void>.delayed(Duration.zero);

    expect(response.statusCode, 200);
    expect(wasCalled, isFalse);
  });

  test('still returns the original response on a 401', () async {
    final mockClient = MockClient((request) async => http.Response('{"detail":"expired"}', 401));
    final client = SessionAwareHttpClient(mockClient, () async {});

    final response = await client.get(Uri.parse('http://example.com/jobs'));

    expect(response.statusCode, 401);
    expect(response.body, contains('expired'));
  });
}
