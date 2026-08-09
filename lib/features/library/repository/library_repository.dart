import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';
import '../models/scan_model.dart';

/// CRUD for scans in Supabase + the matching on-disk directory.
/// On-disk layout is flat: every scan's images/pdf/thumbnails live at
/// `file_system/{scan.id}/`, regardless of folder.
class LibraryRepository {
  final SupabaseClient _client;

  LibraryRepository(this._client);

  String? get _currentUserId => _client.auth.currentUser?.id;

  Future<List<ScanModel>> fetchScans({DateTime? cursor, int limit = AppConstants.scansPaginationLimit}) async {
    if (_currentUserId == null) return [];

    var query = _client
        .from(AppConstants.scansTable)
        .select()
        .eq('user_id', _currentUserId!);

    if (cursor != null) {
      query = query.lt('scan_content_updated_at', cursor.toUtc().toIso8601String());
    }

    final data = await query
        .order('scan_content_updated_at', ascending: false)
        .limit(limit);

    return data.map((json) => ScanModel.fromJson(json)).toList();
  }

  /// Fetch all scans for a specific folder without pagination.
  /// If [folderId] is null, fetches root scans.
  Future<List<ScanModel>> fetchScansForFolder(String? folderId) async {
    if (_currentUserId == null) return [];

    var query = _client
        .from(AppConstants.scansTable)
        .select()
        .eq('user_id', _currentUserId!);

    if (folderId == null) {
      query = query.filter('folder_id', 'is', null);
    } else {
      query = query.eq('folder_id', folderId);
    }

    final data = await query.order('scan_content_updated_at', ascending: false);

    return data.map((json) => ScanModel.fromJson(json)).toList();
  }

  /// Insert a new scan record.
  Future<ScanModel> insertScan(Map<String, dynamic> metadata) async {
    final row = {
      'id': metadata['scan_id'],
      'scan_name': metadata['scan_name'],
      'user_id': _currentUserId,
      'folder_id': metadata['folder_id'],
      'no_of_pages': metadata['no_of_pages'],
      'page_names_in_order': metadata['page_names_in_order'],
      'pdf_quality_level': metadata['pdf_quality_level'],
      'pdf_page_size': metadata['pdf_page_size'],
      'password': metadata['password'],
      if (metadata.containsKey('scan_content_updated_at'))
        'scan_content_updated_at': metadata['scan_content_updated_at'],
      if (metadata.containsKey('thumbnail_gd_backup_id'))
        'thumbnail_gd_backup_id': metadata['thumbnail_gd_backup_id'],
    };

    final data = await _client
        .from(AppConstants.scansTable)
        .insert(row)
        .select()
        .single();

    return ScanModel.fromJson(data);
  }

  Future<void> renameScan(String scanId, String newName) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'scan_name': newName,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', scanId);
  }

  /// Move a scan to a different folder. Pure DB update — disk layout is
  /// flat, so the scan's directory never moves.
  Future<void> moveScan(String scanId, String? newFolderId) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'folder_id': newFolderId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', scanId);
  }

  /// Delete a scan: remove its on-disk dir and its Supabase row.
  Future<void> deleteScan(ScanModel scan) async {
    await FileUtils.deleteDirectory(await FileUtils.scanDirPath(scan.id));
    await _client.from(AppConstants.scansTable).delete().eq('id', scan.id);
  }

  /// Update scan metadata after editing (page order, page count, folder, etc).
  Future<void> updateScan(ScanModel scan, {bool clearThumbnailGdBackupId = false}) async {
    final updates = {
      'scan_name': scan.scanName,
      'folder_id': scan.folderId,
      'no_of_pages': scan.noOfPages,
      'page_names_in_order': scan.pageNamesInOrder,
      'pdf_quality_level': scan.pdfQualityLevel,
      'pdf_page_size': scan.pdfPageSize,
      'password': scan.password,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    
    if (scan.scanContentUpdatedAt != null) {
      updates['scan_content_updated_at'] = scan.scanContentUpdatedAt!.toUtc().toIso8601String();
    }
    
    if (clearThumbnailGdBackupId) {
      updates['thumbnail_gd_backup_id'] = null;
    } else if (scan.thumbnailGdBackupId != null) {
      updates['thumbnail_gd_backup_id'] = scan.thumbnailGdBackupId;
    }

    await _client
        .from(AppConstants.scansTable)
        .update(updates)
        .eq('id', scan.id);
  }

  /// Update just the thumbnail backup ID after a background upload.
  Future<void> updateScanThumbnailBackupId(String scanId, String thumbnailGdBackupId) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'thumbnail_gd_backup_id': thumbnailGdBackupId,
        })
        .eq('id', scanId);
  }

  /// Update backup metadata after successful upload/download.
  Future<void> updateBackupMetadata(String scanId, String? gdBackupId, DateTime lastBackedUpAt) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'scan_gd_backup_id': gdBackupId,
          'last_backed_up_at': lastBackedUpAt.toUtc().toIso8601String(),
        })
        .eq('id', scanId);
  }

  /// Update just the timestamps after a successful download
  Future<void> markDownloadCompleted(String scanId, DateTime now) async {
    await _client
        .from(AppConstants.scansTable)
        .update({
          'last_backed_up_at': now.toUtc().toIso8601String(),
        })
        .eq('id', scanId);
  }

  /// Fetch OCR text for a specific page. Returns null if no text exists.
  Future<String?> fetchOcrText(String scanId, String imageName) async {
    final response = await _client
        .from(AppConstants.scanPagesTable)
        .select('ocr_text')
        .eq('scan_id', scanId)
        .eq('image_name', imageName)
        .maybeSingle();
        
    return response?['ocr_text'] as String?;
  }

  /// Search scans across name and OCR text using the Supabase RPC.
  Future<List<({ScanModel scan, String? matchSnippet, int? matchPageNumber})>> searchScans({
    required String query,
    String? folderId,
    int? minPages,
    int? maxPages,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (_currentUserId == null) return [];

    final response = await _client.rpc('search_user_scans', params: {
      'p_user_id': _currentUserId,
      'p_query': query,
      'p_folder_id': ?folderId,
      'p_min_pages': ?minPages,
      'p_max_pages': ?maxPages,
      if (startDate != null) 'p_start_date': startDate.toUtc().toIso8601String(),
      if (endDate != null) 'p_end_date': endDate.toUtc().toIso8601String(),
    });

    final List<dynamic> data = response;
    
    return data.map((json) {
      final map = Map<String, dynamic>.from(json as Map<String, dynamic>);
      
      // The RPC returns scan_id, but ScanModel expects id
      if (map.containsKey('scan_id') && !map.containsKey('id')) {
        map['id'] = map['scan_id'];
      }
      // The RPC doesn't return user_id, but ScanModel requires it
      map['user_id'] = _currentUserId;

      final snippet = map['match_snippet'] as String?;
      final pageNum = map['match_page_number'] as int?;
      
      return (
        scan: ScanModel.fromJson(map),
        matchSnippet: snippet,
        matchPageNumber: pageNum,
      );
    }).toList();
  }
}
