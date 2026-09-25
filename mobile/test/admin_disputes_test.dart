// The admin dispute-resolution screens: the list must show what's actually
// open, resolving must send the right outcome/note, and failures must be
// shown honestly rather than replaced with a fixed guess.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/admin/admin_disputes_screen.dart';
import 'package:sahayog_mobile/presentation/admin/admin_dispute_resolve_screen.dart';
import 'package:sahayog_mobile/presentation/admin/admin_providers.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';

import 'fakes.dart';

Future<void> _pumpDisputesList(WidgetTester tester, FakeAdminRepository admin) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminRepositoryProvider.overrideWithValue(admin)],
      child: const MaterialApp(home: AdminDisputesScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpResolveScreen(WidgetTester tester, FakeAdminRepository admin) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminRepositoryProvider.overrideWithValue(admin)],
      child: MaterialApp(home: AdminDisputeResolveScreen(job: fakeDisputedJob)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('AdminDisputesScreen', () {
    testWidgets('lists open disputes', (tester) async {
      await _pumpDisputesList(tester, FakeAdminRepository());

      expect(find.text('Fix leaking sink'), findsOneWidget);
      expect(find.text(fakeClientParticipant.fullName), findsOneWidget);
      expect(find.text(fakeProviderParticipant.fullName), findsOneWidget);
    });

    testWidgets('shows an honest empty state once nothing is open', (tester) async {
      await _pumpDisputesList(tester, FakeAdminRepository(const []));

      expect(find.text('No disputes open'), findsOneWidget);
    });

    testWidgets('a load failure is shown, not a blank screen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            disputedJobsProvider.overrideWith(
              (ref) => Future<List<DisputedJob>>.error(
                const AppFailure(FailureKind.server, 'Sahayog is having trouble right now.'),
              ),
            ),
          ],
          child: const MaterialApp(home: AdminDisputesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sahayog is having trouble'), findsOneWidget);
    });
  });

  group('AdminDisputeResolveScreen', () {
    testWidgets('submitting without a note is rejected before calling the repository', (tester) async {
      final admin = FakeAdminRepository();
      await _pumpResolveScreen(tester, admin);

      await tester.scrollUntilVisible(find.text('Submit resolution'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Submit resolution'));
      await tester.pumpAndSettle();

      expect(find.text('A note is required to resolve a dispute.'), findsOneWidget);
      expect(admin.calls, isEmpty);
    });

    testWidgets('CLOSE is the default outcome and submits with the typed note', (tester) async {
      final admin = FakeAdminRepository();
      await _pumpResolveScreen(tester, admin);

      await tester.enterText(find.byType(TextField).last, 'Evidence supports the provider');
      await tester.scrollUntilVisible(find.text('Submit resolution'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Submit resolution'));
      await tester.pumpAndSettle();

      expect(admin.calls, [(fakeDisputedJob.id, 'CLOSE', 'Evidence supports the provider')]);
    });

    testWidgets('selecting Reopen submits REOPEN', (tester) async {
      final admin = FakeAdminRepository();
      await _pumpResolveScreen(tester, admin);

      await tester.tap(find.text('Reopen — not resolved'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Needs more work first');
      await tester.scrollUntilVisible(find.text('Submit resolution'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Submit resolution'));
      await tester.pumpAndSettle();

      expect(admin.calls, [(fakeDisputedJob.id, 'REOPEN', 'Needs more work first')]);
    });

    testWidgets('a real rejection from the backend is shown honestly', (tester) async {
      final admin = FakeAdminRepository()
        ..failure = const AppFailure(FailureKind.rejected, 'Cannot resolve a dispute while the job is CLOSED');
      await _pumpResolveScreen(tester, admin);

      await tester.enterText(find.byType(TextField).last, 'n/a');
      await tester.scrollUntilVisible(find.text('Submit resolution'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Submit resolution'));
      await tester.pumpAndSettle();

      expect(find.text('Cannot resolve a dispute while the job is CLOSED'), findsOneWidget);
    });

    testWidgets('an unrelated failure is not mislabeled', (tester) async {
      final admin = FakeAdminRepository()..failure = const AppFailure.offline();
      await _pumpResolveScreen(tester, admin);

      await tester.enterText(find.byType(TextField).last, 'n/a');
      await tester.scrollUntilVisible(find.text('Submit resolution'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Submit resolution'));
      await tester.pumpAndSettle();

      expect(find.text('Unable to resolve this dispute. Please try again.'), findsNothing);
    });
  });

  group('Profile screen admin entry point', () {
    testWidgets('an admin sees the Admin section', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeAdminUser)),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Disputed jobs'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Disputed jobs'), findsOneWidget);
    });

    testWidgets('a non-admin never sees the Admin section', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Disputed jobs'), findsNothing);
    });
  });
}
