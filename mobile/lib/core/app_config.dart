class AppConfig {
  const AppConfig._();

  /// Backend base URL. Override at build/run time, e.g. for an Android
  /// emulator (where `localhost` refers to the emulator itself, not the
  /// host machine):
  ///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  /// Geoapify's map-tile key — a client-facing key by necessity (a slippy
  /// map requests tiles directly from the device), unlike the *server-side*
  /// Geoapify key that powers address search/reverse-geocoding (see the
  /// backend's GEOAPIFY_API_KEY, never sent to this app). Supplied at build
  /// time, e.g.:
  ///   flutter run --dart-define=GEOAPIFY_API_KEY=your-tile-key
  /// Empty means "no key configured" — [hasGeoapifyKey] is false and every
  /// map falls back to plain OpenStreetMap tiles.
  static const String geoapifyApiKey = String.fromEnvironment('GEOAPIFY_API_KEY', defaultValue: '');

  static bool get hasGeoapifyKey => geoapifyApiKey.isNotEmpty;

  /// The *Web* OAuth client ID Firebase created when Google sign-in was
  /// enabled (Firebase console → Authentication → Sign-in method → Google →
  /// Web SDK configuration) — passed to google_sign_in as `serverClientId`
  /// so the ID token it returns carries this as its `aud` claim, which is
  /// what the backend checks. Supplied at build time, e.g.:
  ///   flutter run --dart-define=GOOGLE_WEB_CLIENT_ID=your-client-id.apps.googleusercontent.com
  static const String googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: '');

  static bool get hasGoogleSignIn => googleWebClientId.isNotEmpty;
}
