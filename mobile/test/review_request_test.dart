// Posting a request: a failure must say what actually happened, not a
// fixed guess about the cause.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/requests/review_request_screen.dart';

import 'fakes.dart';

const _category = Category(id: '1', name: 'Cooking', slug: 'cooking', isActive: true, sortOrder: 0);

Future<void> _pumpReview(WidgetTester tester, {required Object failure}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [jobRepositoryProvider.overrideWithValue(FakeJobRepository()..failure = failure)],
      child: const MaterialApp(
        home: ReviewRequestScreen(
          category: _category,
          title: 'Cooking',
          description: 'Cook dinner for 4',
          offeredAmount: '500.00',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a real rejection is shown honestly', (tester) async {
    await _pumpReview(
      tester,
      failure: const AppFailure(FailureKind.rejected, 'That category is no longer accepting requests.'),
    );

    await tester.tap(find.text('Post Request'));
    await tester.pumpAndSettle();

    expect(find.text('That category is no longer accepting requests.'), findsOneWidget);
  });

  testWidgets('an unrelated failure is not replaced with a made-up cause', (tester) async {
    await _pumpReview(tester, failure: const AppFailure.offline());

    await tester.tap(find.text('Post Request'));
    await tester.pumpAndSettle();

    expect(find.text('No internet connection. Check your network and try again.'), findsOneWidget);
    expect(find.text('Unable to post your request. Please try again.'), findsNothing);
  });
}
