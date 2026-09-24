// Logging out is now behind a confirm dialog, matching every other
// consequential action in the app (cancel a request, raise a dispute,
// withdraw an offer) — previously the one bare one-tap exception.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';

import 'fakes.dart';

Future<InMemoryTokenStorage> _pumpProfile(WidgetTester tester) async {
  final tokenStorage = InMemoryTokenStorage();
  await tokenStorage.save('fake-token');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(FakeUserRepository()),
        tokenStorageProvider.overrideWithValue(tokenStorage),
      ],
      child: const MaterialApp(home: ProfileScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return tokenStorage;
}

void main() {
  testWidgets('tapping Log out asks for confirmation first', (tester) async {
    final tokenStorage = await _pumpProfile(tester);

    await tester.scrollUntilVisible(find.widgetWithText(OutlinedButton, 'Log out'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.text('Log out?'), findsOneWidget);
    // Still logged in — the dialog alone must not have logged anyone out.
    expect(await tokenStorage.read(), 'fake-token');
  });

  testWidgets('cancelling the dialog does not log out', (tester) async {
    final tokenStorage = await _pumpProfile(tester);
    await tester.scrollUntilVisible(find.widgetWithText(OutlinedButton, 'Log out'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(await tokenStorage.read(), 'fake-token');
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('confirming clears the stored session', (tester) async {
    final tokenStorage = await _pumpProfile(tester);
    await tester.scrollUntilVisible(find.widgetWithText(OutlinedButton, 'Log out'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();

    // Both the page's own button and the dialog's confirm button render as
    // an OutlinedButton labelled "Log out" — scope to the dialog so the
    // tap lands on the confirm action, not the (now-obscured) page button.
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(OutlinedButton, 'Log out')),
    );
    await tester.pumpAndSettle();

    expect(await tokenStorage.read(), isNull);
  });
}
