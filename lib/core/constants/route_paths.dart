/// Named route paths used by GoRouter.
class RoutePaths {
  RoutePaths._();

  static const String onboarding = '/onboarding';
  static const String signIn = '/sign-in';

  // ── Main shell tabs ──
  static const String library = '/library';
  static const String finder = '/finder';

  // ── Scanner ──
  static const String scanLoading = '/scan-loading';
  static const String editScan = '/edit-scan';
  static const String newScan = '/new-scan';

  // ── Library sub-routes ──
  static const String scanDetail = '/scan-detail';
  static const String combineScans = '/combine-scans';
  static const String aiChat = '/ai-chat';

  // ── Finder sub-routes ──
  static const String moveScan = '/move-scan';
  static const String folderView = '/folder';

  // ── Settings ──
  static const String settings = '/settings';
  static const String account = '/account';

  // ── Premium ──
  static const String paywall = '/paywall';

  // ── Signature ──
  static const String signatureSpec = '/signature-spec';
  static const String scanPlacement = '/scan-placement';
}
