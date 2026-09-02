import 'package:flutter_dotenv/flutter_dotenv.dart';

enum GDriveScope { appData, file }

/// App-wide configuration constants.
class AppConfig {
  AppConfig._();

  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';

  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  /// Google Web Client ID — required for Google Sign-In on Android.
  static String get googleWebClientId => dotenv.env['GOOGLE_WEB_CLIENT_ID'] ?? '';

  /// iOS Client ID for Google Sign-In.
  static String get googleIosClientId => dotenv.env['GOOGLE_IOS_CLIENT_ID'] ?? '';

  /// RevenueCat public SDK key for Android (starts with 'goog_').
  static String get revenueCatAndroidKey => dotenv.env['REVENUECAT_ANDROID_KEY'] ?? '';

  /// RevenueCat Test Store key — used in debug builds only. Never ship this.
  static String get revenueCatTestKey => dotenv.env['REVENUECAT_TEST_KEY'] ?? '';

  /// Controls whether cloud backup uses the hidden AppData folder or visible My Drive.
  static const GDriveScope gdBackupScope = GDriveScope.file;

  /// The folder name to use in Google Drive when gdBackupScope is GDriveScope.file.
  static const String backupFolderName = 'xpertscanner_internal_storage';
}
