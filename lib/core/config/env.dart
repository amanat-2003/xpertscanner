/// Reads compile-time environment values via `--dart-define`.
///
/// Provide these at run/build time, e.g.:
///   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
class Env {
  static const String supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static const String googleIosClientId =
      String.fromEnvironment('GOOGLE_IOS_CLIENT_ID', defaultValue: '');
  static const String googleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: '');

  static const String appleServiceId =
      String.fromEnvironment('APPLE_SERVICE_ID', defaultValue: '');
  static const String appleRedirectUri =
      String.fromEnvironment('APPLE_REDIRECT_URI', defaultValue: '');

  /// Throws at startup if any required value is missing — fail loudly rather
  /// than at the first network call.
  static void assertConfigured() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'Missing SUPABASE_URL / SUPABASE_ANON_KEY. Pass via --dart-define '
        '(see docs/setup_instructions.md).',
      );
    }
  }
}
