// Renders the main surfaces at device metrics that differ from the 390x844,
// zero-inset, 1.0x-text default every layout was originally built against.
//
// Flutter reports an overflow as a test failure, so simply pumping at these
// metrics catches the whole class of bug — a clipped list under a notch, a
// dialog the keyboard pushes past its bounds, a rail that cannot hold a
// two-line label at a larger font.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/repositories/category_repository.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/client/client_shell.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_shell.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';

import 'fakes.dart';

/// Long names on purpose — a two-line label is what overflows a fixed rail.
const _categories = [
  Category(id: '1', name: 'House Cleaning', slug: 'house_cleaning', isActive: true, sortOrder: 0),
  Category(id: '2', name: 'Appliance Repair', slug: 'appliance_repair', isActive: true, sortOrder: 1),
  Category(id: '3', name: 'Beauty and Personal Care', slug: 'beauty_and_personal_care', isActive: true, sortOrder: 2),
  Category(id: '4', name: 'Moving and Delivery', slug: 'moving_and_delivery', isActive: true, sortOrder: 3),
];

class _Categories implements CategoryRepository {
  @override
  Future<List<Category>> getCategories() async => _categories;
  @override
  Future<Category> getCategory(String id) async => _categories.first;
}

const _jobsJson =
    '[{"id":1,"title":"Cook lunch for fifteen people at short notice","description":"How many people: 15",'
    '"category_id":2,"offered_amount":"3000.00","status":"PUBLISHED","address":"Baneshwor, Kathmandu"}]';

/// A notched iPhone: 47pt status area, 34pt home indicator.
const _notchedTop = 47.0;
const _notchedBottom = 34.0;

Future<void> _pumpShell(
  WidgetTester tester, {
  required bool provider,
  required Size size,
  double textScale = 1.0,
  double topInset = 0,
  double bottomInset = 0,
}) async {
  final dpr = tester.view.devicePixelRatio;
  tester.view.physicalSize = size * dpr;
  tester.view.padding = FakeViewPadding(top: topInset * dpr, bottom: bottomInset * dpr);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider
            .overrideWithValue(FakeUserRepository(provider ? fakeProviderUser : fakeClientUser)),
        categoryRepositoryProvider.overrideWithValue(_Categories()),
        providerCategoryRepositoryProvider.overrideWithValue(
          FakeProviderCategoryRepository(provider ? _categories : const []),
        ),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        bidRepositoryProvider.overrideWithValue(FakeBidRepository()),
        jobRemoteDataSourceProvider.overrideWithValue(
          JobRemoteDataSource(
            client: MockClient((request) async => http.Response(_jobsJson, 200)),
            tokenStorage: InMemoryTokenStorage(),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: provider ? const ProviderShell() : const ClientShell(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            // The shimmer honours this, so a loading state can still settle.
            disableAnimations: true,
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('nav bar clearance', () {
    testWidgets('grows with the device bottom inset instead of being fixed', (tester) async {
      late double flat;
      late double notched;

      Widget probe(void Function(double) capture) => MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.only(bottom: _notchedBottom)),
            child: Builder(
              builder: (context) {
                capture(AppSpacing.navBarClearance(context));
                return const SizedBox.shrink();
              },
            ),
          );

      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(),
        child: Builder(builder: (context) {
          flat = AppSpacing.navBarClearance(context);
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpWidget(probe((v) => notched = v));

      expect(notched - flat, _notchedBottom,
          reason: 'clearance must track the home indicator, not assume it');
      expect(notched, greaterThanOrEqualTo(AppSpacing.bottomNavHeight + _notchedBottom));
    });
  });

  group('client shell', () {
    testWidgets('lays out on a notched iPhone', (tester) async {
      await _pumpShell(tester,
          provider: false,
          size: const Size(390, 844),
          topInset: _notchedTop,
          bottomInset: _notchedBottom);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lays out on a small Android screen', (tester) async {
      await _pumpShell(tester, provider: false, size: const Size(360, 640));
      expect(tester.takeException(), isNull);
    });

    testWidgets('lays out at the maximum clamped text scale', (tester) async {
      // 1.3 is the ceiling main.dart clamps to; the rails must hold two-line
      // labels at that size rather than clipping them.
      await _pumpShell(tester, provider: false, size: const Size(360, 640), textScale: 1.3);
      expect(tester.takeException(), isNull);
    });
  });

  group('keyboard', () {
    testWidgets('the location picker survives the keyboard on a small screen', (tester) async {
      await _pumpShell(tester, provider: true, size: const Size(360, 640));

      // Profile is the last tab in the provider shell.
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      // "My location" now sits further down the page (Profile grew a new
      // activity-stats section above it), which puts it right behind the
      // floating bottom nav bar once scrolled minimally into view — precise
      // pixel-scrolling to dodge that overlay proved flaky (a real drag's
      // fling overshoots, and even a plain jumpTo landed inconsistently).
      // Invoking the tile's own onTap sidesteps the geometry entirely; this
      // test's actual subject is the keyboard/picker interaction below, not
      // how the tap that opens it was delivered.
      await tester.scrollUntilVisible(find.text('My location'), 300, scrollable: find.byType(Scrollable).first);
      tester.widget<SettingsTile>(find.widgetWithText(SettingsTile, 'My location')).onTap!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Set location'), findsOneWidget);

      // A keyboard taking half the screen used to overflow the old manual
      // lat/lng dialog's non-scrollable Column; the picker's search field
      // and bottom confirm panel must survive the same squeeze.
      final dpr = tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(bottom: 300 * dpr);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      expect(find.text('Set location'), findsOneWidget);
    });
  });

  group('provider shell', () {
    testWidgets('lays out on a notched iPhone', (tester) async {
      await _pumpShell(tester,
          provider: true,
          size: const Size(390, 844),
          topInset: _notchedTop,
          bottomInset: _notchedBottom);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lays out on a small Android screen at large text', (tester) async {
      await _pumpShell(tester, provider: true, size: const Size(360, 640), textScale: 1.3);
      expect(tester.takeException(), isNull);
    });
  });
}
