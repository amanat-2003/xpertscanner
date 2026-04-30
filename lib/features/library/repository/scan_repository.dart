import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/models/scan_model.dart';

/// Handles CRUD operations for scans in Supabase and local file system.
class ScanRepository {
  final SupabaseClient _client;

  ScanRepository(this._client);

  String? get _currentUserId => _client.auth.currentUser?.id;

  /// Fetch all scans for the current user, ordered by most recent.
  Future<List<ScanModel>> fetchScans() async {
    if (_currentUserId == null) return [];

    final data = await _client
        .from(AppConstants.scansTable)
        .select()
        .eq('user_id', _currentUserId!)
        .order('created_at', ascending: false);

    return data.map((json) => ScanModel.fromJson(json)).toList();
  }

  /// Insert a new scan record.
  Future<ScanModel> insertScan(Map<String, dynamic> metadata) async {
    final row = {
      'id': metadata['scan_id'],
      'scan_name': metadata['scan_name'],
      'scan_path': metadata['scan_path'],
      'user_id': _currentUserId,
      'folder_name': metadata['folder_name'],
      'no_of_pages': metadata['no_of_pages'],
      'page_names_in_order': metadata['page_names_in_order'],
      'pdf_filename': metadata['pdf_filename'],
    };

    final data = await _client
        .from(AppConstants.scansTable)
        .insert(row)
        .select()
        .single();

    return ScanModel.fromJson(data);
  }

  /// Update scan name in Supabase.
  Future<void> renameScan(String scanId, String newName) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'scan_name': newName,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', scanId);
  }

  /// Move scan to a different folder.
  /// Updates both Supabase record and local file system.
  Future<void> moveScan(ScanModel scan, String? newFolderName) async {
    final fsDir = await FileUtils.fileSystemDir;
    final scanUuid = scan.scanPath.split('/').last;

    // Build new path.
    final newPath = newFolderName != null
        ? '${AppConstants.fileSystemDir}/$newFolderName/$scanUuid'
        : '${AppConstants.fileSystemDir}/$scanUuid';

    final oldFullPath = '${fsDir.parent.path}/${scan.scanPath}';
    final newFullPath = newFolderName != null
        ? '${fsDir.path}/$newFolderName/$scanUuid'
        : '${fsDir.path}/$scanUuid';

    // Move directory on disk.
    await FileUtils.ensureDir(newFullPath);
    final oldImages = await FileUtils.listImages(oldFullPath);
    for (final img in oldImages) {
      final name = img.uri.pathSegments.last;
      await FileUtils.moveFile(img.path, '$newFullPath/$name');
    }

    // Move PDF sub-directory if it exists.
    final oldPdfDir = '${oldFullPath}/${AppConstants.pdfSubDir}';
    final newPdfDir = '${newFullPath}/${AppConstants.pdfSubDir}';
    final pdfFiles = await FileUtils.listImages(oldPdfDir);
    if (pdfFiles.isNotEmpty) {
      await FileUtils.ensureDir(newPdfDir);
      for (final f in pdfFiles) {
        final name = f.uri.pathSegments.last;
        await FileUtils.moveFile(f.path, '$newPdfDir/$name');
      }
    }

    // Remove old directory.
    await FileUtils.deleteDirectory(oldFullPath);

    // Update Supabase.
    await _client
        .from(AppConstants.scansTable)
        .update({
          'scan_path': newPath,
          'folder_name': newFolderName,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', scan.id);
  }

  /// Delete a scan: remove local folder and Supabase row.
  Future<void> deleteScan(ScanModel scan) async {
    // Delete from file system.
    final fsDir = await FileUtils.fileSystemDir;
    final fullPath = '${fsDir.parent.path}/${scan.scanPath}';
    await FileUtils.deleteDirectory(fullPath);

    // Delete from Supabase.
    await _client.from(AppConstants.scansTable).delete().eq('id', scan.id);
  }

  /// Update scan metadata after editing (page order, page count, etc.).
  Future<void> updateScan(ScanModel scan) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'scan_name': scan.scanName,
          'scan_path': scan.scanPath,
          'folder_name': scan.folderName,
          'no_of_pages': scan.noOfPages,
          'page_names_in_order': scan.pageNamesInOrder,
          'pdf_filename': scan.pdfFilename,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', scan.id);
  }
}
