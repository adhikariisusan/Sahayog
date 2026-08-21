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
}
