// Deleting an account is irreversible, so it's behind a confirm dialog —
// same shape as the app's other destructive confirmations (log out, cancel
// a request) — and the whole session must be torn down on success, exactly
// like a normal logout.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';
import 'package:sahayog_mobile/presentation/settings/settings_screen.dart';

import 'fakes.dart';

Future<(InMemoryTokenStorage, FakeUserRepository)> _pumpSettings(WidgetTester tester) async {
  final tokenStorage = InMemoryTokenStorage();
  await tokenStorage.save('fake-token');
  final userRepository = FakeUserRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(userRepository),
        tokenStorageProvider.overrideWithValue(tokenStorage),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return (tokenStorage, userRepository);
}

void main() {
  testWidgets('tapping Delete Account asks for confirmation first', (tester) async {
    final (tokenStorage, userRepository) = await _pumpSettings(tester);

    await tester.scrollUntilVisible(find.text('Delete Account'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Delete Account'));
    await tester.pumpAndSettle();

    expect(find.text('Delete your account?'), findsOneWidget);
    expect(await tokenStorage.read(), 'fake-token');
    expect(userRepository.accountWasDeleted, isFalse);
  });

  testWidgets('cancelling the dialog does not delete the account', (tester) async {
    final (tokenStorage, userRepository) = await _pumpSettings(tester);
    await tester.scrollUntilVisible(find.text('Delete Account'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Delete Account'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(await tokenStorage.read(), 'fake-token');
    expect(userRepository.accountWasDeleted, isFalse);
  });

  testWidgets('confirming deletes the account and clears the session', (tester) async {
    final (tokenStorage, userRepository) = await _pumpSettings(tester);
    await tester.scrollUntilVisible(find.text('Delete Account'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Delete Account'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'my-real-password');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete My Account'));
    await tester.pumpAndSettle();

    expect(userRepository.accountWasDeleted, isTrue);
    expect(userRepository.lastDeleteAccountPassword, 'my-real-password');
    expect(await tokenStorage.read(), isNull);
  });

  testWidgets('a blank password is sent as null, for a Google-only account', (tester) async {
    final (_, userRepository) = await _pumpSettings(tester);
    await tester.scrollUntilVisible(find.text('Delete Account'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Delete Account'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete My Account'));
    await tester.pumpAndSettle();

    expect(userRepository.accountWasDeleted, isTrue);
    expect(userRepository.lastDeleteAccountPassword, isNull);
  });

  testWidgets('a real rejection is shown honestly', (tester) async {
    final (tokenStorage, userRepository) = await _pumpSettings(tester);
    userRepository.deleteAccountFailure = const AppFailure(FailureKind.rejected, 'Incorrect password');

    await tester.scrollUntilVisible(find.text('Delete Account'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Delete Account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wrong-password');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete My Account'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect password'), findsWidgets);
    // The failure must not have quietly logged the account out anyway.
    expect(await tokenStorage.read(), 'fake-token');
  });
}
