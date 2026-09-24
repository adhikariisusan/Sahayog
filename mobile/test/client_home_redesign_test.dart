// The 2026-09-24 Home page redesign: a real search bar in place of the old
// sparkle-icon "Ask for any service..." card, larger category chips, a
// real "Request Now" button on each service card, and a new "How it
// works" section.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/categories_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';

import 'fakes.dart';

Future<void> _pumpHome(WidgetTester tester) async {
  await pumpAppPastSplash(
    tester,
    ProviderScope(
      overrides: [
        isLoggedInProvider.overrideWith((ref) async => true),
        userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
        bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
        jobRemoteDataSourceProvider.overrideWithValue(
          JobRemoteDataSource(client: MockClient((r) async => http.Response('[]', 200)), tokenStorage: InMemoryTokenStorage()),
        ),
      ],
      child: const SahayogApp(),
    ),
  );
}

void main() {
  testWidgets('the old sparkle "Ask for any service..." card is gone', (tester) async {
    await _pumpHome(tester);

    expect(find.text('Ask for any service...'), findsNothing);
  });

  testWidgets('a real search bar replaces it and opens category search on tap', (tester) async {
    await _pumpHome(tester);

    expect(find.byType(SahayogSearchBar), findsOneWidget);
    expect(find.text('Search for a service (e.g. plumbing, cleaning...)'), findsOneWidget);

    await tester.tap(find.byType(SahayogSearchBar));
    await tester.pumpAndSettle();

    expect(find.byType(CategoriesScreen), findsOneWidget);
  });

  testWidgets('the trust strip and a new "How it works" section are present', (tester) async {
    await _pumpHome(tester);

    expect(find.text('Trusted local help'), findsOneWidget);

    // Further down the home ListView than the initial test viewport shows —
    // a lazy ListView doesn't even build offscreen children, so this has
    // to actually scroll to them first.
    await tester.scrollUntilVisible(find.text('How it works'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('How it works'), findsOneWidget);
    expect(find.text('1. Post a request'), findsOneWidget);
    expect(find.text('2. Get proposals'), findsOneWidget);
    expect(find.text('3. Get it done'), findsOneWidget);
  });

  testWidgets('a popular-services card has a real "Request Now" button', (tester) async {
    await _pumpHome(tester);

    await tester.scrollUntilVisible(find.text('Request Now'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Request Now'), findsWidgets);
  });
}
