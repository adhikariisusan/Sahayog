import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/data/datasources/mode_storage.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:sahayog_mobile/domain/repositories/category_repository.dart';

/// Pumps [widget] and flushes [SplashScreen]'s fixed startup delay.
/// `pumpAndSettle` alone won't fire that `Future.delayed` timer, since
/// nothing schedules a new frame while the splash is just waiting — an
/// explicit `pump(duration)` is required to advance the fake clock past it.
Future<void> pumpAppPastSplash(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

class InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> save(String token) async => _token = token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> clear() async => _token = null;
}

class InMemoryModeStorage implements ModeStorage {
  InMemoryModeStorage({MarketplaceMode? initial}) : _mode = initial;

  MarketplaceMode? _mode;

  @override
  Future<void> save(MarketplaceMode mode) async => _mode = mode;

  @override
  Future<MarketplaceMode?> read() async => _mode;
}

const fakeCategory = Category(id: '1', name: 'Cooking', slug: 'cooking', isActive: true, sortOrder: 0);

class FakeCategoryRepository implements CategoryRepository {
  @override
  Future<List<Category>> getCategories() async => [fakeCategory];

  @override
  Future<Category> getCategory(String categoryId) async => fakeCategory;
}
