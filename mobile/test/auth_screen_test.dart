import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/core/google_sign_in_client.dart';
import 'package:sahayog_mobile/data/datasources/auth_remote_data_source.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/social_login_buttons.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/client/client_home_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

import 'fakes.dart';

/// Fields are addressed by key rather than by a label rendered inside them:
/// Sahayog renders the label above the input, so the label text is a sibling
/// of the field, not a descendant.
Finder fieldNamed(String label) => find.byKey(ValueKey(fieldKeyFor(label)));

Future<void> _pumpApp(
  WidgetTester tester,
  http.Client authClient, {
  GoogleSignInClient? googleSignInClient,
}) async {
  await pumpAppPastSplash(
    tester,
    ProviderScope(
      overrides: [
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        authRemoteDataSourceProvider.overrideWithValue(AuthRemoteDataSource(client: authClient)),
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        if (googleSignInClient != null) googleSignInClientProvider.overrideWithValue(googleSignInClient),
      ],
      child: const SahayogApp(),
    ),
  );

  // A logged-out user lands on the onboarding screen after the splash;
  // skip past it, then past role selection, to reach AuthScreen — same as
  // tapping "Get Started" then "I Need a Service" would.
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

void main() {
  testWidgets('logs in successfully and lands on the Client Home screen', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/login');
      return http.Response(jsonEncode({'access_token': 'fake-token'}), 200);
    });

    await _pumpApp(tester, mockClient);

    expect(find.text('Log in'), findsWidgets);
    await tester.enterText(fieldNamed('Email'), 'client@example.com');
    await tester.enterText(fieldNamed('Password'), 'password123');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('shows an error message when login fails', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(jsonEncode({'detail': 'Incorrect email or password'}), 401);
    });

    await _pumpApp(tester, mockClient);

    await tester.enterText(fieldNamed('Email'), 'client@example.com');
    await tester.enterText(fieldNamed('Password'), 'wrong-pass');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Incorrect email or password'), findsOneWidget);
  });

  testWidgets('toggling to register shows the full name field and no role selector', (WidgetTester tester) async {
    final mockClient = MockClient((request) async => http.Response('{}', 200));

    await _pumpApp(tester, mockClient);

    await tester.ensureVisible(find.text("Don't have an account? Register"));
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    expect(fieldNamed('Full name'), findsOneWidget);
    expect(find.text('Client'), findsNothing);
    expect(find.text('Provider'), findsNothing);
  });

  testWidgets('registers successfully and lands on the Client Home screen', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/register');
      return http.Response(jsonEncode({'access_token': 'fake-token'}), 201);
    });

    await _pumpApp(tester, mockClient);
    await tester.ensureVisible(find.text("Don't have an account? Register"));
    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();

    await tester.enterText(fieldNamed('Email'), 'new@example.com');
    await tester.enterText(fieldNamed('Full name'), 'Newly Registered');
    await tester.enterText(fieldNamed('Phone number'), '+9779800000000');
    await tester.enterText(fieldNamed('Password'), 'password123');
    await tester.enterText(fieldNamed('Confirm password'), 'password123');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Create account'));
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('short password fails validation without calling the API', (WidgetTester tester) async {
    var wasCalled = false;
    final mockClient = MockClient((request) async {
      wasCalled = true;
      return http.Response('{}', 200);
    });

    await _pumpApp(tester, mockClient);

    await tester.enterText(fieldNamed('Email'), 'client@example.com');
    await tester.enterText(fieldNamed('Password'), 'short');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(wasCalled, isFalse);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
  });

  testWidgets('Google sign-in logs an existing account straight in', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/auth/google');
      return http.Response(jsonEncode({'needs_registration': false, 'access_token': 'fake-token'}), 200);
    });

    await _pumpApp(tester, mockClient, googleSignInClient: FakeGoogleSignInClient());
    await tester.ensureVisible(find.byType(SocialLoginButtons));
    await tester.tap(find.text('G'));
    await tester.pumpAndSettle();

    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('Google sign-in for a brand-new user asks for a phone number then registers',
      (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/google') {
        return http.Response(
          jsonEncode({
            'needs_registration': true,
            'signup_token': 'fake-signup-token',
            'full_name': 'New Googler',
          }),
          200,
        );
      }
      expect(request.url.path, '/auth/google/complete-registration');
      expect(jsonDecode(request.body)['signup_token'], 'fake-signup-token');
      expect(jsonDecode(request.body)['phone_number'], '+9779800000009');
      return http.Response(jsonEncode({'access_token': 'fake-token'}), 201);
    });

    await _pumpApp(tester, mockClient, googleSignInClient: FakeGoogleSignInClient());
    await tester.ensureVisible(find.byType(SocialLoginButtons));
    await tester.tap(find.text('G'));
    // Not pumpAndSettle: the sheet's lone field auto-focuses, and its
    // blinking cursor reschedules frames forever — same reasoning as
    // device_metrics_test.dart's bounded pumps around a real tile fetch.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('One last thing, New Googler'), findsOneWidget);
    await tester.enterText(fieldNamed('Phone number'), '+9779800000009');
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('cancelling the Google account picker does nothing', (WidgetTester tester) async {
    var wasCalled = false;
    final mockClient = MockClient((request) async {
      wasCalled = true;
      return http.Response('{}', 200);
    });

    await _pumpApp(tester, mockClient, googleSignInClient: FakeGoogleSignInClient(idToken: null));
    await tester.ensureVisible(find.byType(SocialLoginButtons));
    await tester.tap(find.text('G'));
    await tester.pumpAndSettle();

    expect(wasCalled, isFalse);
    expect(find.text('Log in'), findsWidgets);
  });
}
