// Draft persistence on the guided request flow: leaving CreateRequestScreen
// mid-fill (back button, switching apps, the OS reclaiming memory) must not
// throw away what was already typed — and a request that actually posts
// must not leave a stale draft behind to resurface later.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';
import 'package:sahayog_mobile/presentation/requests/review_request_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _category = Category(id: '1', name: 'Cooking', slug: 'cooking', isActive: true, sortOrder: 0);

Future<void> _pumpCreate(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: CreateRequestScreen(category: _category)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('typed answers survive leaving and re-entering the screen', (tester) async {
    await _pumpCreate(tester);

    // "How many people are you cooking for?" — the first field on step 0.
    await tester.enterText(find.byType(TextFormField).first, '4');
    await tester.pump();

    // Leave the screen entirely (disposes CreateRequestScreen) and open a
    // fresh instance for the same category, as if the person came back
    // later.
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpCreate(tester);

    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('a different category does not see another category\'s draft', (tester) async {
    await _pumpCreate(tester);
    await tester.enterText(find.byType(TextFormField).first, '4');
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pumpWidget(
      const MaterialApp(
        home: CreateRequestScreen(
          category: Category(id: '2', name: 'Gardening', slug: 'gardening', isActive: true, sortOrder: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4'), findsNothing);
  });

  testWidgets('posting successfully clears the saved draft for that category', (tester) async {
    SharedPreferences.setMockInitialValues({requestDraftKey('cooking'): '{"step":0}'});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [jobRepositoryProvider.overrideWithValue(FakeJobRepository())],
        child: MaterialApp(
          initialRoute: AuthGate.routeName,
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ReviewRequestScreen(
                    category: _category,
                    title: 'Cooking',
                    description: 'Cook dinner for 4',
                    offeredAmount: '500.00',
                  ),
                ),
              ),
              child: const Text('open review'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open review'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Post Request'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(requestDraftKey('cooking')), isNull);
  });
}
