/// Directory + filename conventions inside applicationDocumentsDirectory.
///
/// All physical paths in the app are built by joining these segments to
/// `path_provider.getApplicationDocumentsDirectory()`. Keep these constants
/// stable — `scan_path` rows in Supabase are stored relative to the docs dir
/// and rely on these names.
class StoragePaths {
  /// Root user-visible directory shown in the Finder tab.
  static const String fileSystemRoot = 'file_system';

  /// Buffer between flutter_doc_scanner and Edit Scan save/discard.
  static const String tempScanned = 'temporary_scanned_images';

  /// PDF subfolder inside each saved scan folder.
  static const String pdfSubdir = 'pdf';
}
