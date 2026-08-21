import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/mode_storage.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';

final modeStorageProvider = Provider<ModeStorage>((ref) => SharedPreferencesModeStorage());

/// The user's current buy/sell mode. Null until first chosen (fresh
/// install, or first login on this device). Persisted per-device, not
/// per-account — deliberately survives logout/login of the same device.
class ActiveModeNotifier extends AsyncNotifier<MarketplaceMode?> {
  @override
  Future<MarketplaceMode?> build() {
    return ref.watch(modeStorageProvider).read();
  }

  Future<void> setMode(MarketplaceMode mode) async {
    await ref.read(modeStorageProvider).save(mode);
    state = AsyncData(mode);
  }
}

final activeModeProvider = AsyncNotifierProvider<ActiveModeNotifier, MarketplaceMode?>(ActiveModeNotifier.new);
