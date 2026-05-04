import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/constants/route_paths.dart';
import '../core/logger/app_logger.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/auth/views/sign_in_page.dart';
import '../features/auth/views/sign_up_page.dart';
import '../features/finder/views/folder_view_page.dart';
import '../features/finder/views/move_scan_page.dart';
import '../features/library/models/scan_model.dart';
import '../features/library/views/scan_detail_page.dart';
import '../features/onboarding/views/onboarding_page.dart';
import '../features/scanner/views/edit_scan_page.dart';
import '../features/settings/views/account_page.dart';
import '../features/settings/views/settings_page.dart';
import '../features/shell/views/main_shell.dart';

/// GoRouter configuration with auth-guard redirect.
class AppRouter {
  AppRouter._();

  static GoRouter router(AuthProvider authProvider) {
    return GoRouter(
      initialLocation: RoutePaths.library,
      debugLogDiagnostics: false,

      // ── Auth redirect guard ──
      redirect: (context, state) {
        final isAuthenticated = authProvider.isAuthenticated;
        final isAuthRoute =
            state.matchedLocation == RoutePaths.signIn ||
            state.matchedLocation == RoutePaths.signUp ||
            state.matchedLocation == RoutePaths.onboarding;

        // Custom standard print with color
        logger.logBlue('Navigating to: ${state.matchedLocation}');
        logger.logYellow('isAuthenticated: $isAuthenticated');

        // Not authenticated → send to onboarding.
        // if (!isAuthenticated) {
        if (!isAuthenticated && !isAuthRoute) {
          logger.logOrange('Redirecting to onboarding...');
          return RoutePaths.onboarding;
        }

        // Authenticated but on auth route → send to library.
        if (isAuthenticated && isAuthRoute) {
          logger.logGreen('Authenticated, redirecting to library...');
          return RoutePaths.library;
        }

        return null; // No redirect needed.
      },

      // Listen to auth state changes to trigger redirect.
      refreshListenable: authProvider,

      routes: [
        // ── Onboarding ──
        GoRoute(
          path: RoutePaths.onboarding,
          builder: (_, __) => const OnboardingPage(),
        ),

        // ── Auth ──
        GoRoute(
          path: RoutePaths.signIn,
          builder: (_, __) => const SignInPage(),
        ),
        GoRoute(
          path: RoutePaths.signUp,
          builder: (_, __) => const SignUpPage(),
        ),

        // ── Main shell (Library + Finder tabs) ──
        GoRoute(
          path: RoutePaths.library,
          builder: (_, __) => const MainShell(),
        ),
        GoRoute(path: RoutePaths.finder, builder: (_, __) => const MainShell()),

        // ── Edit scan ──
        GoRoute(
          path: RoutePaths.editScan,
          builder: (_, __) => const EditScanPage(),
        ),

        // ── Scan detail (Hero destination) ──
        GoRoute(
          path: RoutePaths.scanDetail,
          builder: (_, state) {
            final scan = state.extra as ScanModel;
            return ScanDetailPage(scan: scan);
          },
        ),

        // ── Move scan ──
        GoRoute(
          path: RoutePaths.moveScan,
          builder: (_, state) {
            final scan = state.extra as ScanModel;
            return MoveScanPage(scan: scan);
          },
        ),

        // ── Folder view (path-param: folder name) ──
        GoRoute(
          path: '${RoutePaths.folderView}/:name',
          builder: (_, state) {
            final name = state.pathParameters['name']!;
            return FolderViewPage(folderName: name);
          },
        ),

        // ── Settings ──
        GoRoute(
          path: RoutePaths.settings,
          builder: (_, __) => const SettingsPage(),
        ),
        GoRoute(
          path: RoutePaths.account,
          builder: (_, __) => const AccountPage(),
        ),
      ],
    );
  }
}
