import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstract so tests can substitute an in-memory fake instead of touching
/// the real shared_preferences platform channel, which isn't available in
/// widget tests.
abstract class ModeStorage {
  Future<void> save(MarketplaceMode mode);
  Future<MarketplaceMode?> read();
}

class SharedPreferencesModeStorage implements ModeStorage {
  static const _modeKey = 'active_mode';

  @override
  Future<void> save(MarketplaceMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modeKey, mode.name);
  }

  @override
  Future<MarketplaceMode?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_modeKey);
    for (final mode in MarketplaceMode.values) {
      if (mode.name == value) return mode;
    }
    return null;
  }
}
