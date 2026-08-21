import 'package:sahayog_mobile/data/datasources/mode_storage.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';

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
