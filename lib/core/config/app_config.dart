/// Supabase project configuration.
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = 'https://pdbfrizfnvsrbdupiqua.supabase.co';

  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBkYmZyaXpmbnZzcmJkdXBpcXVhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzczNzUwMjQsImV4cCI6MjA5Mjk1MTAyNH0.bJmh9HYpXihv_euwiE1m7VtnGYLliGgV8agoU0APfks';

  /// Google Web Client ID — required for Google Sign-In on Android.
  static const String googleWebClientId =
      '893295212479-cauqso60m4gus6c6aqv4i4efv4e01iqs.apps.googleusercontent.com';

  /// iOS Client ID for Google Sign-In.
  static const String googleIosClientId =
      '893295212479-t7j7q3bof2tvpbdk0d70td1o041feh85.apps.googleusercontent.com';
}
