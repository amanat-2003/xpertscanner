/// Central place for table names, path segments, and other constants.
class AppConstants {
  AppConstants._();

  // ── Supabase table names ──
  static const String usersTable = 'users';
  static const String scansTable = 'scans';
  static const String foldersTable = 'folders';
  static const String appFeaturesTable = 'app_features';
  static const String appConfigTable = 'app_config';
  static const String scanPagesTable = 'scan_pages';

  // ── Local file-system path segments ──
  static const String fileSystemDir = 'file_system';
  static const String pickedSignaturesDir = 'picked_signatures';
  static const String tempScannedImagesDir = 'temporary_scanned_images';
  static const String pdfSubDir = 'pdf';
  static const String thumbnailSubDir = 'thumbnail';
  static const String remoteThumbnailsCacheDir = 'remote_thumbnails_cache';

  // ── Google Drive Sync ──
  static const String gdThumbnailsFolder = 'thumbnails';

  // ── Thumbnails ──
  /// Max number of cached page thumbnails per scan (used by featured card).
  static const int thumbnailsPerScan = 1;

  /// Resize target width in pixels for cached page thumbnails.
  static const int thumbnailWidth = 300;

  // ── Image Decoding & Caching ──
  static const int minThumbnailCacheWidth = 150;
  static const int maxThumbnailCacheWidth = 600;
  static const int defaultThumbnailCacheWidth = 350;
  static const int minViewerCacheWidth = 500;
  static const int maxViewerCacheWidth = 2000;

  // ── Scanner config ──
  static const int maxScanPages = 100;
  static const double scanImageQuality = 1.0;

  // ── PDF filename suffixes ──
  static const String pdfOriginalSuffix = '_original';
  static const String pdfCompressedSuffix = '_compressed';

  // ── Pagination ──
  static const int scansPaginationLimit = 15;

  // ── AI Assistant ──
  /// Free chat requests per user per UTC day. Keep in sync with
  /// AI_DAILY_LIMIT in docs/supabase/functions/ai-assistant-v2/index.ts.
  static const int aiDailyRequestLimit = 10;

  // ── Auto Download ──
  static const int autoDownloadLimit = 7;

  // ── Animations & UI ──
  static const Duration animationDurationFast = Duration(milliseconds: 150);
  static const Duration animationDurationStandard = Duration(milliseconds: 200);
  static const Duration animationDurationSlow = Duration(milliseconds: 300);
  static const double thumbnailScalePushIn = 0.95;
  static const double thumbnailOverlayOpacity = 0.3;

  // ── Office Export ──
  static const String officeExportTempDir = 'office_exports';
  /// Standard printable width of an A4 page in Word (accounting for standard margins).
  static const double wordExportPageWidth = 450.0;
  /// Standard printable height of an A4 page in Word (accounting for standard margins).
  static const double wordExportPageHeight = 650.0;
}
