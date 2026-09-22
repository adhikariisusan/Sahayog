// The security-question path on ForgotPasswordScreen: works with zero
// email/SMTP configuration, unlike the emailed-code path (see
// forgot_password_test.dart).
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

const _questionsJson = [
  {'id': 1, 'text': 'What city were you born in?'},
  {'id': 2, 'text': "What was your first pet's name?"},
];

Future<void> _pumpToSecurityQuestionsStep(WidgetTester tester, http.Client authClient) async {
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

  await tester.ensureVisible(find.text('Forgot password?'));
  await tester.tap(find.text('Forgot password?'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Answer my security questions'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('finding the questions moves to the answers + new-password step', (tester) async {
    Uri? requestedUri;
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/security-questions/start') {
        requestedUri = request.url;
        return http.Response(jsonEncode(_questionsJson), 200);
      }
      return http.Response('{}', 200);
    });
    await _pumpToSecurityQuestionsStep(tester, mockClient);

    await tester.enterText(fieldNamed('Email'), 'client@example.com');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(requestedUri?.path, '/auth/password-reset/security-questions/start');
    expect(find.text('What city were you born in?'), findsOneWidget);
    expect(find.text("What was your first pet's name?"), findsOneWidget);
  });

  testWidgets('no account/questions shows the real error, not a silent nothing', (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/security-questions/start') {
        return http.Response(
          jsonEncode({'detail': "No account found, or security questions aren't set up for it."}),
          404,
        );
      }
      return http.Response('{}', 200);
    });
    await _pumpToSecurityQuestionsStep(tester, mockClient);

    await tester.enterText(fieldNamed('Email'), 'nobody@example.com');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining("No account found, or security questions aren't set up for it."),
      findsOneWidget,
    );
  });

  testWidgets('correct answers reset the password and sign in', (tester) async {
    Object? confirmedBody;
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/security-questions/start') {
        return http.Response(jsonEncode(_questionsJson), 200);
      }
      if (request.url.path == '/auth/password-reset/security-questions/confirm') {
        confirmedBody = jsonDecode(request.body);
        return http.Response(jsonEncode({'access_token': 'fake-token'}), 200);
      }
      return http.Response('{}', 200);
    });
    await _pumpToSecurityQuestionsStep(tester, mockClient);
    await tester.enterText(fieldNamed('Email'), 'client@example.com');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldNamed('New password'), 'brand-new-pass');
    await tester.enterText(fieldNamed('Confirm new password'), 'brand-new-pass');
    // The two answer fields share the "Your answer" label, so address them
    // positionally (question 1's field comes before question 2's).
    await tester.enterText(find.byType(TextFormField).at(0), 'Kathmandu');
    await tester.enterText(find.byType(TextFormField).at(1), 'Whiskers');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();

    expect(confirmedBody, {
      'email': 'client@example.com',
      'answers': [
        {'question_id': 1, 'answer': 'Kathmandu'},
        {'question_id': 2, 'answer': 'Whiskers'},
      ],
      'new_password': 'brand-new-pass',
    });
    expect(find.byType(ClientHomeScreen), findsOneWidget);
  });

  testWidgets('a wrong answer is shown honestly', (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/auth/password-reset/security-questions/start') {
        return http.Response(jsonEncode(_questionsJson), 200);
      }
      if (request.url.path == '/auth/password-reset/security-questions/confirm') {
        return http.Response(jsonEncode({'detail': "Those answers don't match our records."}), 400);
      }
      return http.Response('{}', 200);
    });
    await _pumpToSecurityQuestionsStep(tester, mockClient);
    await tester.enterText(fieldNamed('Email'), 'client@example.com');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'wrong');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
    await tester.enterText(fieldNamed('New password'), 'brand-new-pass');
    await tester.enterText(fieldNamed('Confirm new password'), 'brand-new-pass');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();

    expect(find.textContaining("Those answers don't match our records."), findsOneWidget);
  });

  testWidgets('choosing a different way returns to the method choice', (tester) async {
    await _pumpToSecurityQuestionsStep(tester, MockClient((request) async => http.Response('{}', 200)));

    expect(find.text('Email'), findsOneWidget);
    await tester.tap(find.text('Choose a different way'));
    await tester.pumpAndSettle();

    expect(find.text('Answer my security questions'), findsOneWidget);
    expect(find.text('Email me a code'), findsOneWidget);
  });
}
