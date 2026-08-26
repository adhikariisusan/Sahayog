import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/onboarding/role_selection_screen.dart';

void main() {
  testWidgets('selecting "I Need a Service" opens AuthScreen for CLIENT', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoleSelectionScreen()));

    await tester.tap(find.text('I Need a Service'));
    await tester.pumpAndSettle();

    final authScreen = tester.widget<AuthScreen>(find.byType(AuthScreen));
    expect(authScreen.role, 'CLIENT');
    expect(find.text('I Need a Service'), findsOneWidget);
  });

  testWidgets("selecting \"I'm a Service Provider\" opens AuthScreen for PROVIDER", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RoleSelectionScreen()));

    await tester.tap(find.text("I'm a Service Provider"));
    await tester.pumpAndSettle();

    final authScreen = tester.widget<AuthScreen>(find.byType(AuthScreen));
    expect(authScreen.role, 'PROVIDER');
    expect(find.text("I'm a Service Provider"), findsOneWidget);
  });
}
