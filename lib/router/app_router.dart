import 'package:go_router/go_router.dart';
import '../core/constants/route_paths.dart';
import '../core/logger/app_logger.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/auth/views/sign_in_page.dart';
import '../features/finder/views/folder_view_page.dart';
import '../features/finder/views/move_scan_page.dart';
import '../features/library/models/scan_model.dart';
import '../features/library/views/scan_detail_page.dart';
import '../features/library/views/combine_scans_view.dart';
import '../features/ai_assistant/views/ai_chat_view.dart';
import '../features/new_or_edit_scan/views/new_scan_page.dart';
import '../features/onboarding/views/onboarding_page.dart';
import '../features/new_or_edit_scan/views/edit_scan_page.dart';
import '../features/shell/views/widgets/scan_loading_overlay.dart';
import '../features/settings/views/account_page.dart';
import '../features/premium/views/paywall_page.dart';
import '../features/settings/views/settings_page.dart';
import '../features/shell/views/main_shell.dart';
import '../features/signature/screens/signature_specification_page.dart';
import '../features/signature/screens/scan_placement_page.dart';

/// GoRouter configuration with auth-guard redirect.
class AppRouter {
  AppRouter._();

  static GoRouter router(AuthProvider authProvider) {
    return GoRouter(
      initialLocation: RoutePaths.onboarding,
      debugLogDiagnostics: false,

      // ── Auth redirect guard ──
      redirect: (context, state) {
        final isAuthenticated = authProvider.isAuthenticated;
        final isAuthRoute =
            state.matchedLocation == RoutePaths.signIn ||
            state.matchedLocation == RoutePaths.onboarding;

        // Custom standard print with color
        logger.logBlue('Navigating to: ${state.matchedLocation}');
        logger.logYellow('isAuthenticated: $isAuthenticated');

        // Not authenticated → send to onboarding.
        if (!isAuthenticated && !isAuthRoute) {
          logger.logOrange('Redirecting to onboarding...');
          return RoutePaths.onboarding;
        }

        // Authenticated but on auth route → send to library.
        if (isAuthenticated && isAuthRoute) {
          logger.logGreen('Authenticated, redirecting to library...');
          return RoutePaths.library;
        }

        logger.logRed('route redirect returning null');
        return null; // No redirect needed.
      },

      // Listen to auth state changes to trigger redirect.
      refreshListenable: authProvider,

      routes: [
        // ── Onboarding ──
        GoRoute(
          path: RoutePaths.onboarding,
          builder: (_, _) => const OnboardingPage(),
        ),

        // ── Auth ──
        GoRoute(path: RoutePaths.signIn, builder: (_, _) => const SignInPage()),

        // ── Main shell (Library + Finder tabs) ──
        GoRoute(path: RoutePaths.library, builder: (_, _) => const MainShell()),
        GoRoute(path: RoutePaths.finder, builder: (_, _) => const MainShell()),

        // ── Scan loading overlay (transparent; Hero source for scan FAB) ──
        GoRoute(
          path: RoutePaths.scanLoading,
          pageBuilder: (_, _) => CustomTransitionPage(
            opaque: false,
            barrierDismissible: false,
            transitionDuration: const Duration(milliseconds: 500),
            reverseTransitionDuration: const Duration(milliseconds: 700),
            child: const ScanLoadingOverlay(),
            transitionsBuilder: (_, _, _, child) => child,
          ),
        ),

        // ── Edit scan ──
        GoRoute(
          path: RoutePaths.editScan,
          builder: (_, state) {
            final args =
                state.extra as ({ScanModel scan, List<String> imagePaths});
            return EditScanPage(
              initialScan: args.scan,
              tempImagePaths: args.imagePaths,
            );
          },
        ),

        // ── New scan (local-state session; receives scanned pages via extra) ──
        GoRoute(
          path: RoutePaths.newScan,
          builder: (_, state) {
            final args =
                state.extra as ({List<String> imagePaths, String scanName});
            return NewScanPage(
              initialImagePaths: args.imagePaths,
              initialScanName: args.scanName,
            );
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

        // ── AI Chat ──
        GoRoute(
          path: RoutePaths.aiChat,
          builder: (_, state) {
            final scan = state.extra as ScanModel;
            return AiChatView(scan: scan);
          },
        ),

        // ── Combine Scans ──
        GoRoute(
          path: RoutePaths.combineScans,
          builder: (_, state) {
            final initialScan = state.extra as ScanModel?;
            return CombineScansView(initialScan: initialScan);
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

        // ── Folder view (path-param: folder id; rename-stable URL) ──
        GoRoute(
          path: '${RoutePaths.folderView}/:id',
          builder: (_, state) {
            final id = state.pathParameters['id']!;
            return FolderViewPage(folderId: id);
          },
        ),

        // ── Premium paywall ──
        GoRoute(
          path: RoutePaths.paywall,
          builder: (_, _) => const PaywallPage(),
        ),

        // ── Settings ──
        GoRoute(
          path: RoutePaths.settings,
          builder: (_, _) => const SettingsPage(),
        ),
        GoRoute(
          path: RoutePaths.account,
          builder: (_, _) => const AccountPage(),
        ),

        // ── Signature ──
        GoRoute(
          path: RoutePaths.signatureSpec,
          builder: (_, state) {
            final scan = state.extra as ScanModel;
            return SignatureSpecificationPage(scan: scan);
          },
        ),
        GoRoute(
          path: RoutePaths.scanPlacement,
          builder: (_, state) {
            final scan = state.extra as ScanModel;
            return ScanPlacementPage(scan: scan);
          },
        ),
      ],
    );
  }
}
