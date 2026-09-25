import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/onboarding/role_selection_screen.dart';

void main() {
  testWidgets('selecting "Find Help" opens AuthScreen for CLIENT', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoleSelectionScreen()));

    await tester.tap(find.text('Find Help'));
    await tester.pumpAndSettle();

    final authScreen = tester.widget<AuthScreen>(find.byType(AuthScreen));
    expect(authScreen.role, 'CLIENT');
    expect(find.text('Find Help'), findsOneWidget);
  });

  testWidgets("selecting \"Offer Services\" opens AuthScreen for PROVIDER", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RoleSelectionScreen()));

    await tester.tap(find.text("Offer Services"));
    await tester.pumpAndSettle();

    final authScreen = tester.widget<AuthScreen>(find.byType(AuthScreen));
    expect(authScreen.role, 'PROVIDER');
    expect(find.text("Offer Services"), findsOneWidget);
  });
}
