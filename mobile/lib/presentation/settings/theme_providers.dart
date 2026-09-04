import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's appearance choice, persisted across launches.
///
/// Uses `shared_preferences`, which the project already depends on, rather
/// than introducing storage architecture for a single enum. Nothing in the
/// domain or data layer is involved: this is a presentation preference.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'sahayog.theme_mode';

  @override
  ThemeMode build() {
    // Start on the system setting and adopt the stored choice as soon as
    // disk answers. Blocking startup on a preference read would put a frame
    // of nothing in front of the splash.
    _restore();
    return ThemeMode.system;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_key);
      if (stored == null) return;
      final restored = ThemeMode.values.where((m) => m.name == stored).firstOrNull;
      if (restored != null) state = restored;
    } catch (_) {
      // A preference we cannot read is not worth surfacing — the system
      // default is a perfectly good answer.
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {
      // The switch still took effect for this session.
    }
  }

  /// What the visible Light/Dark switch drives. "System" is still supported
  /// as a stored value, but the user-facing control is deliberately the two
  /// concrete choices — a tri-state toggle is harder to understand, and this
  /// app is explicitly aimed at people who are not confident with phones.
  ///
  /// [isCurrentlyDark] comes from the theme actually being rendered, not from
  /// [state]: under [ThemeMode.system] the stored value alone cannot say which
  /// appearance is on screen, and the switch must reflect what the user sees.
  Future<void> toggle({required bool isCurrentlyDark}) =>
      setMode(isCurrentlyDark ? ThemeMode.light : ThemeMode.dark);
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
