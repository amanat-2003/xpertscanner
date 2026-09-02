import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'app.dart';
import 'core/config/app_config.dart';
import 'core/logger/app_logger.dart';
import 'features/backup/services/background_sync_service.dart';

/// Entry point — initialize Supabase, configure system UI, and run the app.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await dotenv.load(fileName: ".env");
 
  // Render content behind status bar and system navigation bar.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
  ));

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );

  // Initialize background service for Google Drive sync
  try {
    await initializeBackgroundService();
  } catch (e) {
    logger.logRed('Failed to initialize background service: $e');
  }

  runApp(const App());
}
