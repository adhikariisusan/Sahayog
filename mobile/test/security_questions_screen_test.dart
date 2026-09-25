// Setting up (or changing) account-recovery security questions from
// Profile: two distinct questions, both answered, saved for real.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';
import 'package:sahayog_mobile/presentation/profile/security_questions_screen.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';

import 'fakes.dart';

Future<FakeUserRepository> _openScreen(WidgetTester tester) async {
  final userRepository = FakeUserRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [userRepositoryProvider.overrideWithValue(userRepository)],
      child: const MaterialApp(home: SecurityQuestionsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return userRepository;
}

Future<void> _pickQuestion(WidgetTester tester, int dropdownIndex, String questionText) async {
  await tester.tap(find.byType(DropdownButtonFormField<String>).at(dropdownIndex));
  await tester.pumpAndSettle();
  await tester.tap(find.text(questionText).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the entry point is reachable from Profile', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [userRepositoryProvider.overrideWithValue(FakeUserRepository())],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Account recovery'), 300, scrollable: find.byType(Scrollable).first);
    tester.widget<SettingsTile>(find.widgetWithText(SettingsTile, 'Account recovery')).onTap!();
    await tester.pumpAndSettle();

    expect(find.byType(SecurityQuestionsScreen), findsOneWidget);
  });

  testWidgets('saving two distinct questions and answers succeeds', (tester) async {
    final userRepository = await _openScreen(tester);

    await _pickQuestion(tester, 0, 'What city were you born in?');
    await _pickQuestion(tester, 1, "What was your first pet's name?");
    await tester.enterText(find.byType(TextFormField).at(0), 'Kathmandu');
    await tester.enterText(find.byType(TextFormField).at(1), 'Whiskers');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final saved = userRepository.lastSetSecurityAnswers;
    expect(saved, isNotNull);
    expect(saved!.map((a) => a.questionId).toSet(), {'1', '2'});
    expect(saved.map((a) => a.answer).toSet(), {'Kathmandu', 'Whiskers'});
  });

  testWidgets('picking the same question twice is rejected before any request', (tester) async {
    final userRepository = await _openScreen(tester);

    await _pickQuestion(tester, 0, 'What city were you born in?');
    await _pickQuestion(tester, 1, 'What city were you born in?');
    await tester.enterText(find.byType(TextFormField).at(0), 'Kathmandu');
    await tester.enterText(find.byType(TextFormField).at(1), 'Kathmandu again');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(userRepository.lastSetSecurityAnswers, isNull);
    expect(find.text('Choose two different questions.'), findsOneWidget);
  });

  testWidgets('a failed save is shown honestly', (tester) async {
    final userRepository = FakeUserRepository()
      ..failure = const AppFailure(FailureKind.rejected, 'One of those questions is no longer available.');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [userRepositoryProvider.overrideWithValue(userRepository)],
        child: const MaterialApp(home: SecurityQuestionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await _pickQuestion(tester, 0, 'What city were you born in?');
    await _pickQuestion(tester, 1, "What was your first pet's name?");
    await tester.enterText(find.byType(TextFormField).at(0), 'Kathmandu');
    await tester.enterText(find.byType(TextFormField).at(1), 'Whiskers');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('One of those questions is no longer available.'), findsOneWidget);
  });
}
