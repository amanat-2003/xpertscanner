import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/providers/theme_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/finder/providers/finder_provider.dart';
import 'features/finder/repository/finder_repository.dart';
import 'features/library/providers/library_provider.dart';
import 'features/library/providers/search_provider.dart';
import 'features/library/repository/library_repository.dart';
import 'features/onboarding/providers/onboarding_provider.dart';
import 'features/onboarding/providers/tutorial_provider.dart';
import 'features/onboarding/repository/onboarding_repository.dart';
import 'features/new_or_edit_scan/providers/scanner_provider.dart';
import 'features/new_or_edit_scan/repository/scanner_repository.dart';
import 'core/repository/app_config_repository.dart';
import 'features/premium/providers/premium_provider.dart';
import 'features/premium/repository/premium_repository.dart';
import 'features/shell/providers/navigation_provider.dart';
import 'features/signature/providers/signature_provider.dart';
import 'features/backup/providers/backup_provider.dart';
import 'features/backup/providers/sync_state_provider.dart';
import 'features/backup/repositories/backup_repository.dart';
import 'features/library/providers/ocr_provider.dart';
import 'features/ai_assistant/providers/ai_tts_provider.dart';
import 'router/app_router.dart';
import 'core/utils/snackbar_utils.dart';

/// Root widget — sets up MultiProvider and MaterialApp.router.
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return MultiProvider(
      providers: [
        // ── Theme (must be first so all children can read it) ──
        ChangeNotifierProvider(create: (_) => ThemeProvider()..load()),

        // ── Auth ──
        ChangeNotifierProvider(
          create: (_) => AuthProvider(AuthRepository(supabase)),
        ),

        // ── Onboarding ──
        ChangeNotifierProvider(
          create: (_) => OnboardingProvider(OnboardingRepository(supabase)),
        ),

        // ── Tutorial ──
        ChangeNotifierProvider(
          create: (_) => TutorialProvider()..loadState(),
        ),

        // ── Library (must be created before Scanner so we can hand the
        //    same ScanRepository to the scanner for in-place edits) ──
        ChangeNotifierProvider(
          create: (_) => LibraryProvider(LibraryRepository(supabase)),
        ),

        // ── Search (depends on LibraryRepository) ──
        ChangeNotifierProvider(
          create: (_) => SearchProvider(LibraryRepository(supabase)),
        ),


        // ── OCR ──
        ChangeNotifierProvider(
          create: (_) => OcrProvider(),
          lazy: false,
        ),

        // ── Scanner ──
        ChangeNotifierProvider(
          create: (_) =>
              ScannerProvider(ScannerRepository()),
        ),

        // ── Finder ──
        ChangeNotifierProvider(
          create: (_) => FinderProvider(
            FinderRepository(supabase),
            LibraryRepository(supabase),
          ),
        ),

        // ── Signature ──
        ChangeNotifierProvider(
          create: (_) => SignatureProvider(supabase)..fetchSignature(),
        ),

        // ── Navigation ──
        ChangeNotifierProvider(create: (_) => NavigationProvider()),

        // ── Backup ──
        ChangeNotifierProvider(create: (_) => BackupProvider(BackupRepository())),

        // ── Sync State (depends on LibraryProvider, SearchProvider, and FinderProvider) ──
        ChangeNotifierProxyProvider3<LibraryProvider, SearchProvider, FinderProvider, SyncStateProvider>(
          create: (_) => SyncStateProvider(),
          update: (_, libraryProvider, searchProvider, finderProvider, syncStateProvider) {
            return syncStateProvider!..updateProviders(libraryProvider, searchProvider, finderProvider);
          },
        ),

        // ── Premium / subscriptions ──
        ChangeNotifierProvider(
          create: (_) => PremiumProvider(
            PremiumRepository(),
            AppConfigRepository(supabase),
          )..initialize(),
          // lazy: false,
        ),

        // ── AI TTS ──
        ChangeNotifierProvider(
          create: (_) => AiTtsProvider(),
        ),
      ],
      child: const RouterApp(),
    );
  }
}

class RouterApp extends StatefulWidget {
  const RouterApp({super.key});

  @override
  State<RouterApp> createState() => _RouterAppState();
}

class _RouterAppState extends State<RouterApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // We defer GoRouter creation until we have access to context with providers.
    // However, since we need to read AuthProvider in initState, we can just use
    // read<AuthProvider>() which is safe in initState (as long as it doesn't listen).
    _router = AppRouter.router(context.read<AuthProvider>());
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, theme, _) {
        return MaterialApp.router(
          title: 'XpertScanner',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: theme.themeMode,
          routerConfig: _router,
          scaffoldMessengerKey: SnackbarUtils.messengerKey,
        );
      },
    );
  }
}
