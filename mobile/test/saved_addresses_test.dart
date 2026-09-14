// The saved-addresses screen: list, empty state, delete, and honest error
// surfacing — same shape as admin_disputes_test.dart. Adding an address goes
// through the interactive map picker, which isn't exercised here (see
// context/progress-tracker.md's verification-limit note); that path is
// covered by manual device verification instead.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/saved_address.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/location/saved_addresses_screen.dart';

import 'fakes.dart';

const _home = SavedAddress(id: '1', label: 'Home', address: 'Baneshwor, Kathmandu', latitude: 27.7, longitude: 85.3);
const _office = SavedAddress(id: '2', label: 'Office', address: 'Durbar Marg, Kathmandu', latitude: 27.71, longitude: 85.31);

Future<void> _pump(WidgetTester tester, FakeSavedAddressRepository repository) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [savedAddressRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(home: SavedAddressesScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists saved addresses', (tester) async {
    await _pump(tester, FakeSavedAddressRepository(addresses: const [_home, _office]));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Baneshwor, Kathmandu'), findsOneWidget);
    expect(find.text('Office'), findsOneWidget);
  });

  testWidgets('shows an empty state with a way to add one', (tester) async {
    await _pump(tester, FakeSavedAddressRepository());

    expect(find.text('No saved addresses yet'), findsOneWidget);
    expect(find.text('Add an address'), findsOneWidget);
  });

  testWidgets('a load failure is shown, not a blank screen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          savedAddressesProvider.overrideWith(
            (ref) => Future<List<SavedAddress>>.error(
              const AppFailure(FailureKind.server, 'Sahayog is having trouble right now.'),
            ),
          ),
        ],
        child: const MaterialApp(home: SavedAddressesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sahayog is having trouble'), findsOneWidget);
  });

  testWidgets('deleting an address removes it from the list', (tester) async {
    final repository = FakeSavedAddressRepository(addresses: const [_home, _office]);
    await _pump(tester, repository);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsNothing);
    expect(find.text('Office'), findsOneWidget);
  });

  testWidgets('declining the delete confirmation keeps the address', (tester) async {
    final repository = FakeSavedAddressRepository(addresses: const [_home]);
    await _pump(tester, repository);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('a failed delete shows what actually happened', (tester) async {
    final repository = FakeSavedAddressRepository(addresses: const [_home])
      ..failure = const AppFailure(FailureKind.rejected, 'That address is already gone.');
    await _pump(tester, repository);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('That address is already gone.'), findsOneWidget);
  });
}
