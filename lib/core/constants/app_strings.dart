/// User-facing copy. Centralised so we can swap to i18n later.
class AppStrings {
  static const String appName = 'XpertScanner';
  static const String appTagline = 'Scan smarter. Find faster.';

  // Generic
  static const String continueLabel = 'Continue';
  static const String cancel = 'Cancel';
  static const String confirm = 'Confirm';
  static const String save = 'Save';
  static const String discard = 'Discard';
  static const String delete = 'Delete';
  static const String rename = 'Rename';
  static const String move = 'Move';
  static const String share = 'Share';
  static const String done = 'Done';
  static const String retry = 'Retry';
  static const String openSettings = 'Open settings';

  // Errors
  static const String genericError = 'Something went wrong. Please try again.';
  static const String networkError =
      'Network unavailable. Check your connection.';
  static const String authError = 'Sign-in failed. Please try again.';

  // Onboarding
  static const String onboardingTitle = 'Everything you need to digitise paper';
  static const String getStarted = 'Get started';

  // Auth
  static const String continueWithGoogle = 'Continue with Google';
  static const String continueWithApple = 'Continue with Apple';
  static const String continueWithEmail = 'Continue with Email';
  static const String signIn = 'Sign in';
  static const String signUp = 'Sign up';
  static const String forgotPassword = 'Forgot password?';
  static const String email = 'Email';
  static const String password = 'Password';
  static const String fullName = 'Full name';
  static const String createAccount = 'Create account';
  static const String alreadyHaveAccount = 'Already have an account?';
  static const String dontHaveAccount = "Don't have an account?";
  static const String resetPassword = 'Reset password';
  static const String resetEmailSent =
      'If an account exists, a reset email has been sent.';

  // Permissions
  static const String cameraPermissionDenied =
      'Camera permission is needed to scan documents.';
  static const String photosPermissionDenied =
      'Photos access is needed to save images to your gallery.';
  static const String permissionPermanentlyDenied =
      'Permission is permanently denied. Open settings to enable it.';

  // Tabs
  static const String library = 'Library';
  static const String finder = 'Finder';

  // Library
  static const String featuredScan = 'Most recent';
  static const String noScansYet = 'No scans yet';
  static const String noScansHint = 'Tap the button below to scan your first document.';
  static const String saveImagesToGallery = 'Save images to gallery';
  static const String sharePdf = 'Share PDF';
  static const String more = 'More';
  static const String editScan = 'Edit scan';
  static const String setPassword = 'Set password (Coming soon)';
  static const String signThisDoc = 'Sign this doc (Coming soon)';
  static const String print = 'Print (Coming soon)';
  static const String comingSoon = 'Coming soon';

  // Edit Scan
  static const String scanName = 'Scan name';
  static const String location = 'Location';
  static const String addPages = 'Add pages';
  static const String saveAsOriginalPdf = 'Save as Original PDF';
  static const String saveAsCompressedPdf = 'Save as Compressed PDF';
  static const String pdfQuality = 'PDF quality';
  static const String original = 'Original';
  static const String compressed = 'Compressed';
  static const String discardScan = 'Discard scan?';
  static const String discardScanBody =
      'All scanned pages will be deleted. This cannot be undone.';
  static const String generatingPdf = 'Generating PDF…';

  // Finder
  static const String newFolder = 'New folder';
  static const String folderName = 'Folder name';
  static const String invalidFolderName =
      'Folder name cannot be empty or contain \\ / : * ? " < > |.';
  static const String duplicateFolderName =
      'A folder with this name already exists.';
  static const String emptyFolder = 'This folder is empty.';

  // Move
  static const String moveTo = 'Move to';
  static const String chooseDestination = 'Choose a destination';
  static const String rootFolderLabel = 'Home';
}
