/// All go_router path constants in one place.
class RoutePaths {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';

  static const String auth = '/auth';
  static const String authSignIn = '/auth/sign-in';
  static const String authSignUp = '/auth/sign-up';
  static const String authForgotPassword = '/auth/forgot-password';

  static const String library = '/library';
  static const String finder = '/finder';
  static const String finderFolder = '/finder/folder/:folderId';

  static const String editScan = '/edit-scan';
  static const String moveScan = '/move-scan/:scanId';
  static const String scanViewer = '/scan/:scanId';

  static String finderFolderFor(String folderId) => '/finder/folder/$folderId';
  static String moveScanFor(String scanId) => '/move-scan/$scanId';
  static String scanViewerFor(String scanId) => '/scan/$scanId';
}
