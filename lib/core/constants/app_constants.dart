/// Central place for table names, path segments, and other constants.
class AppConstants {
  AppConstants._();

  // ── Supabase table names ──
  static const String usersTable = 'users';
  static const String scansTable = 'scans';
  static const String foldersTable = 'folders';
  static const String appFeaturesTable = 'app_features';

  // ── Local file-system path segments ──
  static const String fileSystemDir = 'file_system';
  static const String tempScannedImagesDir = 'temporary_scanned_images';
  static const String pdfSubDir = 'pdf';

  // ── Scanner config ──
  static const int maxScanPages = 100;
  static const double scanImageQuality = 1.0;

  // ── PDF filename suffixes ──
  static const String pdfOriginalSuffix = '_original';
  static const String pdfCompressedSuffix = '_compressed';
}
