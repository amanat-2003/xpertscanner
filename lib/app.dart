import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/providers/theme_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/finder/providers/finder_provider.dart';
import 'features/finder/repository/finder_repository.dart';
import 'features/library/providers/library_provider.dart';
import 'features/library/repository/scan_repository.dart';
import 'features/onboarding/providers/onboarding_provider.dart';
import 'features/onboarding/repository/onboarding_repository.dart';
import 'features/scanner/providers/scanner_provider.dart';
import 'features/scanner/repository/scanner_repository.dart';
import 'features/shell/providers/navigation_provider.dart';
import 'router/app_router.dart';

/// Root widget — sets up MultiProvider and MaterialApp.router.
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return MultiProvider(
      providers: [
        // ── Theme (must be first so all children can read it) ──
        ChangeNotifierProvider(
          create: (_) => ThemeProvider()..load(),
        ),

        // ── Auth ──
        ChangeNotifierProvider(
          create: (_) => AuthProvider(AuthRepository(supabase)),
        ),

        // ── Onboarding ──
        ChangeNotifierProvider(
          create: (_) => OnboardingProvider(OnboardingRepository(supabase)),
        ),

        // ── Library (must be created before Scanner so we can hand the
        //    same ScanRepository to the scanner for in-place edits) ──
        ChangeNotifierProvider(
          create: (_) => LibraryProvider(ScanRepository(supabase)),
        ),

        // ── Scanner ──
        ChangeNotifierProvider(
          create: (_) => ScannerProvider(
            ScannerRepository(),
            ScanRepository(supabase),
          ),
        ),

        // ── Finder ──
        ChangeNotifierProvider(
          create: (_) => FinderProvider(FinderRepository(supabase)),
        ),

        // ── Navigation ──
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          final router = AppRouter.router(context);

          return MaterialApp.router(
            title: 'XpertScanner',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: theme.themeMode,
            routerConfig: router,
          );
        },
      ),
    );
  }
}
