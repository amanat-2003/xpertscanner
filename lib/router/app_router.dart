import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/constants/route_paths.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/auth/views/sign_in_page.dart';
import '../features/auth/views/sign_up_page.dart';
import '../core/widgets/scan_actions/move_scan_page.dart';
import '../core/models/scan_model.dart';
import '../features/finder/views/folder_view_page.dart';
import '../features/library/views/scan_detail_page.dart';
import '../features/onboarding/views/onboarding_page.dart';
import '../features/scanner/views/edit_scan_page.dart';
import '../features/settings/views/settings_page.dart';
import '../features/shell/views/main_shell.dart';

/// GoRouter configuration with auth-guard redirect.
class AppRouter {
  AppRouter._();

  static GoRouter router(BuildContext context) {
    final authProvider = context.read<AuthProvider>();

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

        // Not authenticated → send to onboarding.
        if (!isAuthenticated && !isAuthRoute) {
          return RoutePaths.onboarding;
        }

        // Authenticated but on auth route → send to library.
        if (isAuthenticated && isAuthRoute) {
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

        // ── Edit scan (optional ScanModel via extra to edit existing) ──
        GoRoute(
          path: RoutePaths.editScan,
          builder: (_, state) {
            final extra = state.extra;
            return EditScanPage(scan: extra is ScanModel ? extra : null);
          },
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

        // ── Folder view (Finder → folder tap) ──
        GoRoute(
          path: '${RoutePaths.folderView}/:folderName',
          builder: (_, state) {
            final name = state.pathParameters['folderName']!;
            return FolderViewPage(folderName: name);
          },
        ),

        // ── Settings (Avatar tap) ──
        GoRoute(
          path: RoutePaths.settings,
          builder: (_, __) => const SettingsPage(),
        ),
      ],
    );
  }
}
