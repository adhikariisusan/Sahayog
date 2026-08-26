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
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

import 'fakes.dart';

Future<void> _pumpApp(WidgetTester tester, http.Client authClient) async {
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
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'client@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'password123');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('shows an error message when login fails', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(jsonEncode({'detail': 'Incorrect email or password'}), 401);
    });

    await _pumpApp(tester, mockClient);

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'client@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'wrong-pass');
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

    expect(find.widgetWithText(TextFormField, 'Full name'), findsOneWidget);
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

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'new@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Full name'), 'Newly Registered');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone number'), '+9779800000000');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'password123');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm password'), 'password123');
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

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'client@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'short');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(wasCalled, isFalse);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
  });
}
