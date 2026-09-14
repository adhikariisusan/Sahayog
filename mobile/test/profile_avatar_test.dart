// Updating the profile picture: a failure must say what actually happened,
// not a fixed guess about the cause.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';

import 'fakes.dart';

Future<void> _openAndSaveAvatar(WidgetTester tester, Object failure) async {
  final userRepository = FakeUserRepository()..failure = failure;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [userRepositoryProvider.overrideWithValue(userRepository)],
      child: const MaterialApp(home: ProfileScreen()),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byType(SahayogAvatar));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'https://example.com/me.jpg');
  await tester.tap(find.widgetWithText(FilledButton, 'Save'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a real rejection is shown honestly', (tester) async {
    await _openAndSaveAvatar(
      tester,
      const AppFailure(FailureKind.rejected, 'That link is not a valid image.'),
    );

    expect(find.text('That link is not a valid image.'), findsOneWidget);
  });

  testWidgets('an unrelated failure is not replaced with a made-up cause', (tester) async {
    await _openAndSaveAvatar(tester, const AppFailure.offline());

    expect(find.text('No internet connection. Check your network and try again.'), findsOneWidget);
    expect(find.text('Unable to update your picture. Please try again.'), findsNothing);
  });
}
