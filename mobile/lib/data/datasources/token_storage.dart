import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstract so tests can substitute an in-memory fake instead of touching
/// the real Keychain/Keystore platform channel, which isn't available in
/// widget tests.
abstract class TokenStorage {
  Future<void> save(String token);
  Future<String?> read();
  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // The Data Protection Keychain requires a keychain-access-groups
            // entitlement tied to a real Apple Developer Team ID; this app is
            // unsigned for local dev, so it always fails with -34018. Fall
            // back to the legacy keychain, which doesn't need that entitlement.
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  static const _tokenKey = 'auth_token';

  final FlutterSecureStorage _storage;

  @override
  Future<void> save(String token) => _storage.write(key: _tokenKey, value: token);

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> clear() => _storage.delete(key: _tokenKey);
}
