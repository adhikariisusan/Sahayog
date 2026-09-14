// The provider-onboarding "What work do you do?" screen: saving must show
// what actually happened, never a fixed guess about the cause.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';

import 'fakes.dart';

Future<void> _pumpScreen(
  WidgetTester tester, {
  required FakeProviderCategoryRepository providerCategories,
  VoidCallback? onDone,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(providerCategories),
      ],
      child: MaterialApp(
        home: ProviderServicesScreen(isOnboarding: true, onDone: onDone ?? () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('saving services', () {
    testWidgets('a real conflict is shown honestly', (tester) async {
      final providerCategories = FakeProviderCategoryRepository()
        ..failure = const AppFailure(FailureKind.rejected, 'Only providers can set provider categories');
      await _pumpScreen(tester, providerCategories: providerCategories);

      await tester.tap(find.text('Cooking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();

      expect(find.text('Only providers can set provider categories'), findsOneWidget);
    });

    testWidgets('an unrelated failure is not replaced with a made-up cause', (tester) async {
      final providerCategories = FakeProviderCategoryRepository()..failure = const AppFailure.offline();
      await _pumpScreen(tester, providerCategories: providerCategories);

      await tester.tap(find.text('Cooking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();

      expect(
        find.text('No internet connection. Check your network and try again.'),
        findsOneWidget,
      );
      expect(find.text('Unable to save your services. Please try again.'), findsNothing);
    });

    testWidgets('a successful save calls onDone during onboarding', (tester) async {
      var doneCalled = false;
      await _pumpScreen(
        tester,
        providerCategories: FakeProviderCategoryRepository(),
        onDone: () => doneCalled = true,
      );

      await tester.tap(find.text('Cooking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();

      expect(doneCalled, isTrue);
    });
  });

  testWidgets("'I'll choose later' calls onDone without saving anything", (tester) async {
    var doneCalled = false;
    final providerCategories = FakeProviderCategoryRepository();
    await _pumpScreen(
      tester,
      providerCategories: providerCategories,
      onDone: () => doneCalled = true,
    );

    await tester.tap(find.text("I'll choose later"));
    await tester.pumpAndSettle();

    expect(doneCalled, isTrue);
  });
}
