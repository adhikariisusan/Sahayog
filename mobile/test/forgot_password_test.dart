// Forgot password: email a code, then redeem it for a new password and a
// fresh session — end to end from the login screen's own "Forgot
// password?" link.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/client/client_home_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

import 'fakes.dart';

Finder fieldNamed(String label) => find.byKey(ValueKey(fieldKeyFor(label)));

Future<void> _pumpToLogin(WidgetTester tester, http.Client authClient) async {
  await pumpAppPastSplash(
    tester,
    ProviderScope(
      overrides: [
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        authRemoteDataSourceProvider.overrideWithValue(AuthRemoteDataSource(client: authClient)),
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
      ],
      child: const SahayogApp(),
    ),
  );

  final getStarted = find.text('Get Started');
  if (getStarted.evaluate().isNotEmpty) {
    await tester.tap(getStarted);
    await tester.pumpAndSettle();
  }
  final needAService = find.text('I Need a Service');
  if (needAService.evaluate().isNotEmpty) {
    await tester.tap(needAService);
    await tester.pumpAndSettle();
  }
}

/// Opens ForgotPasswordScreen and picks the emailed-code method — the
/// screen also offers a security-questions method (see
/// forgot_password_security_questions_test.dart), but every test in this
/// file exercises the email path specifically.
Future<void> _openForgotPassword(WidgetTester tester) async {
  await tester.enterText(fieldNamed('Email'), 'client@example.com');
  await tester.ensureVisible(find.text('Forgot password?'));
  await tester.tap(find.text('Forgot password?'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Email me a code'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the link only appears on the login tab, not while registering', (tester) async {
    await _pumpToLogin(tester, MockClient((request) async => http.Response('{}', 200)));

    expect(find.text('Forgot password?'), findsOneWidget);

    await tester.ensureVisible(find.text("Don't have an account? Register"));
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    expect(find.text('Forgot password?'), findsNothing);
  });

  testWidgets('pre-fills the email already typed on the login form', (tester) async {
    await _pumpToLogin(tester, MockClient((request) async => http.Response('{}', 200)));

    await _openForgotPassword(tester);

    expect(fieldNamed('Email'), findsOneWidget);
    final field = tester.widget<TextFormField>(fieldNamed('Email'));
    expect(field.controller!.text, 'client@example.com');
  });

  testWidgets('requesting a code moves to the code + new-password step', (tester) async {
    Uri? requestedUri;
    Object? requestedBody;
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/request') {
        requestedUri = request.url;
        requestedBody = jsonDecode(request.body);
        return http.Response(jsonEncode({'detail': 'sent'}), 200);
      }
      return http.Response('{}', 200);
    });
    await _pumpToLogin(tester, mockClient);
    await _openForgotPassword(tester);

    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();

    expect(requestedUri?.path, '/auth/password-reset/request');
    expect(requestedBody, {'email': 'client@example.com'});
    expect(find.text('Reset code'), findsOneWidget);
  });

  testWidgets('a failed request (e.g. email unconfigured) is shown, not silently ignored', (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/request') {
        return http.Response(jsonEncode({'detail': "Email isn't configured."}), 503);
      }
      return http.Response('{}', 200);
    });
    await _pumpToLogin(tester, mockClient);
    await _openForgotPassword(tester);

    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();

    // 5xx errors are deliberately shown as a generic "try again" message
    // app-wide (see api_error.dart's failureFor), not the raw server
    // detail — this just proves the failure surfaces at all.
    expect(find.textContaining('having trouble right now'), findsOneWidget);
    // Still on the email step — a failed request must not pretend a code
    // was sent.
    expect(find.text('Reset code'), findsNothing);
  });

  testWidgets('confirming with a valid code resets the password and signs in', (tester) async {
    Object? confirmedBody;
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/request') {
        return http.Response(jsonEncode({'detail': 'sent'}), 200);
      }
      if (request.url.path == '/auth/password-reset/confirm') {
        confirmedBody = jsonDecode(request.body);
        return http.Response(jsonEncode({'access_token': 'fake-token'}), 200);
      }
      return http.Response('{}', 200);
    });
    await _pumpToLogin(tester, mockClient);
    await _openForgotPassword(tester);
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldNamed('Reset code'), '123456');
    await tester.enterText(fieldNamed('New password'), 'brand-new-pass');
    await tester.enterText(fieldNamed('Confirm new password'), 'brand-new-pass');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();

    expect(confirmedBody, {
      'email': 'client@example.com',
      'code': '123456',
      'new_password': 'brand-new-pass',
    });
    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('mismatched passwords are rejected before any request is made', (tester) async {
    var confirmCalled = false;
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/request') {
        return http.Response(jsonEncode({'detail': 'sent'}), 200);
      }
      if (request.url.path == '/auth/password-reset/confirm') {
        confirmCalled = true;
      }
      return http.Response('{}', 200);
    });
    await _pumpToLogin(tester, mockClient);
    await _openForgotPassword(tester);
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldNamed('Reset code'), '123456');
    await tester.enterText(fieldNamed('New password'), 'brand-new-pass');
    await tester.enterText(fieldNamed('Confirm new password'), 'does-not-match');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();

    expect(confirmCalled, isFalse);
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('an invalid code is shown honestly and stays on the same step', (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/request') {
        return http.Response(jsonEncode({'detail': 'sent'}), 200);
      }
      if (request.url.path == '/auth/password-reset/confirm') {
        return http.Response(jsonEncode({'detail': 'That code is invalid or has expired.'}), 400);
      }
      return http.Response('{}', 200);
    });
    await _pumpToLogin(tester, mockClient);
    await _openForgotPassword(tester);
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldNamed('Reset code'), '000000');
    await tester.enterText(fieldNamed('New password'), 'brand-new-pass');
    await tester.enterText(fieldNamed('Confirm new password'), 'brand-new-pass');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();

    expect(find.textContaining('That code is invalid or has expired.'), findsOneWidget);
    expect(find.text('Reset code'), findsOneWidget);
  });
}
