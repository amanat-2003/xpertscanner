import '../constants/route_paths.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/onboarding/providers/onboarding_provider.dart';

/// Pure function used by GoRouter.redirect to enforce the gating rules:
///
///   !hasSeenOnboarding             → /onboarding
///   hasSeenOnboarding && anon      → /auth
///   hasSeenOnboarding && signedIn  → null (allow target)
///
/// Returning `null` means "no redirect, current location is fine".
class AuthGuard {
  AuthGuard._();

  static String? redirect({
    required String location,
    required AuthProvider auth,
    required OnboardingProvider onboarding,
  }) {
    // Wait until both providers have loaded their persisted state. The splash
    // route renders a spinner while this is true.
    if (!onboarding.initialised || !auth.initialised) {
      if (location == RoutePaths.splash) return null;
      return RoutePaths.splash;
    }

    final onAuthRoute = location.startsWith(RoutePaths.auth);
    final onOnboarding = location.startsWith(RoutePaths.onboarding);
    final onSplash = location == RoutePaths.splash;

    if (!onboarding.hasSeenOnboarding) {
      return onOnboarding ? null : RoutePaths.onboarding;
    }

    if (!auth.signedIn) {
      return onAuthRoute ? null : RoutePaths.auth;
    }

    // Signed in: bounce away from auth/onboarding/splash to library.
    if (onAuthRoute || onOnboarding || onSplash) {
      return RoutePaths.library;
    }
    return null;
  }
}
