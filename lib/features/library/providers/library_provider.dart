import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/utils/retry_utils.dart';
import '../models/scan_model.dart';
import '../repository/library_repository.dart';
import '../services/ocr_queue_service.dart';
import '../../backup/utils/sync_helper.dart';
import '../../backup/services/thumbnail_sync_service.dart';

/// Manages the list of user scans for the Library tab.
class LibraryProvider extends ChangeNotifier {
  final LibraryRepository _repo;

  LibraryProvider(this._repo);

  List<ScanModel> _scans = [];
  List<ScanModel> get scans => _scans;

  final Set<String> _localScanIds = {};
  bool isScanLocal(String scanId) => _localScanIds.contains(scanId);

  void setScanLocal(String scanId, bool isLocal) {
    if (isLocal) {
      if (_localScanIds.add(scanId)) notifyListeners();
    } else {
      if (_localScanIds.remove(scanId)) notifyListeners();
    }
  }

  Map<String, List<ScanModel>>? _groupedScansCache;
  void _invalidateGroupCache() {
    _groupedScansCache = null;
  }

  Future<void> _updateLocalScanIdsCache() async {
    try {
      final fsDir = await FileUtils.fileSystemDir;
      if (!await fsDir.exists()) return;
      
      final entities = await fsDir.list().toList();
      final newLocalIds = <String>{};
      
      for (final entity in entities) {
        if (entity is Directory) {
          final id = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '');
          if (id.isNotEmpty) {
            final contents = await entity.list().take(1).toList();
            if (contents.isNotEmpty) {
              newLocalIds.add(id);
            }
          }
        }
      }
      
      _localScanIds.clear();
      _localScanIds.addAll(newLocalIds);
    } catch (_) {}
  }

  /// The most recently saved/updated scan.
  ScanModel? get featuredScan => _scans.isNotEmpty ? _scans.first : null;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isFetchingMore = false;
  bool get isFetchingMore => _isFetchingMore;

  bool _hasMoreScans = true;
  bool get hasMoreScans => _hasMoreScans;

  static const int _pageSize = AppConstants.scansPaginationLimit;

  String? _error;
  String? get error => _error;

  /// Pull-to-refresh or initial load for scans.
  Future<void> loadScans() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await RetryUtils.withRetry(() => _repo.fetchScans(limit: _pageSize));
      _scans = fetched;
      _hasMoreScans = fetched.length == _pageSize;
      _invalidateGroupCache();
      await _updateLocalScanIdsCache();
      
      final scansDirPath = (await FileUtils.fileSystemDir).path;
      ThumbnailSyncService.instance.initialize(fetched, scansDirPath);
      
      _triggerAutoUploads(fetched);
      _triggerAutoDownloads();
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to load scans: $_error');
    } finally {
      _isLoading = false;
      _isFetchingMore = false;
      notifyListeners();
    }
  }

  /// Fetch the next page of scans.
  Future<void> loadMoreScans() async {
    if (_isFetchingMore || !_hasMoreScans || _scans.isEmpty) return;

    _isFetchingMore = true;
    notifyListeners();

    try {
      final cursor = _scans.last.scanContentUpdatedAt ?? _scans.last.createdAt;
      final fetched = await RetryUtils.withRetry(() => _repo.fetchScans(cursor: cursor, limit: _pageSize));
      
      _scans.addAll(fetched);
      _hasMoreScans = fetched.length == _pageSize;
      _invalidateGroupCache();
      await _updateLocalScanIdsCache();
      _triggerAutoUploads(fetched);
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to load more scans: $_error');
    } finally {
      _isFetchingMore = false;
      notifyListeners();
    }
  }

  /// Check if a scan with the given name exists in [folderId]'s scope
  /// (root when null). Mirrors the partial-unique-index pair on the DB.
  /// Pass [excludeScanId] to skip the current scan when editing.
  bool scanNameExists(String name, {String? folderId, String? excludeScanId}) {
    final lower = name.toLowerCase();
    return _scans.any(
      (s) =>
          s.folderId == folderId &&
          s.scanName.toLowerCase() == lower &&
          s.id != excludeScanId,
    );
  }

  /// Insert a scan record and refresh the list.
  Future<void> insertScan(Map<String, dynamic> metadata) async {
    try {
      final scan = await RetryUtils.withRetry(() => _repo.insertScan(metadata));
      _scans.insert(0, scan);
      _localScanIds.add(scan.id);
      _sortScans();
      _triggerAutoUploads([scan]);
      notifyListeners();
      OcrQueueService.instance.processNext();
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to save scan: $_error');
      notifyListeners();
      rethrow;
    }
  }

  /// Rename a scan. Takes the full model so we can scope the duplicate
  /// check to the scan's folder (per-folder uniqueness).
  Future<void> renameScan(ScanModel scan, String newName) async {
    if (scanNameExists(newName, folderId: scan.folderId)) {
      throw Exception('A scan with that name exists in this folder.');
    }

    await _repo.renameScan(scan.id, newName);

    final index = _scans.indexWhere((s) => s.id == scan.id);
    if (index != -1) {
      _scans[index] = _scans[index].copyWith(scanName: newName);
      _invalidateGroupCache();
      notifyListeners();
    }
  }

  /// Move a scan to a different folder (null = root). Pre-checks for a
  /// name collision in the destination folder so the user gets a friendly
  /// error instead of a Postgres unique-violation.
  Future<void> moveScan(ScanModel scan, String? newFolderId) async {
    if (newFolderId == scan.folderId) return;

    if (scanNameExists(scan.scanName, folderId: newFolderId)) {
      throw Exception(
        'A scan named "${scan.scanName}" already exists in the destination.',
      );
    }

    await _repo.moveScan(scan.id, newFolderId);

    final index = _scans.indexWhere((s) => s.id == scan.id);
    if (index != -1) {
      _scans[index] = ScanModel(
        id: scan.id,
        scanName: scan.scanName,
        userId: scan.userId,
        folderId: newFolderId,
        noOfPages: scan.noOfPages,
        pageNamesInOrder: scan.pageNamesInOrder,
        pdfQualityLevel: scan.pdfQualityLevel,
        password: scan.password,
        scanGdBackupId: scan.scanGdBackupId,
        lastBackedUpAt: scan.lastBackedUpAt,
        scanContentUpdatedAt: scan.scanContentUpdatedAt,
        createdAt: scan.createdAt,
        updatedAt: DateTime.now(),
      );
      _invalidateGroupCache();
      notifyListeners();
    }
  }

  /// Delete a scan (files + Supabase row).
  Future<void> deleteScan(ScanModel scan) async {
    await _repo.deleteScan(scan);
    _scans.removeWhere((s) => s.id == scan.id);
    _localScanIds.remove(scan.id);
    _invalidateGroupCache();
    notifyListeners();
  }

  /// Update scan after editing.
  Future<void> updateScan(ScanModel scan, {bool clearThumbnailGdBackupId = false}) async {
    await _repo.updateScan(scan, clearThumbnailGdBackupId: clearThumbnailGdBackupId);
    final index = _scans.indexWhere((s) => s.id == scan.id);
    if (index != -1) {
      _scans[index] = scan;
      _sortScans();
      _triggerAutoUploads([scan]);
      notifyListeners();
    }
    OcrQueueService.instance.processNext();
  }

  /// Reflect a mid-session scan change (e.g. page delete) in the in-memory
  /// list without writing to Supabase — the caller already persisted the row.
  void syncScanInMemory(ScanModel scan) {
    final index = _scans.indexWhere((s) => s.id == scan.id);
    if (index != -1) {
      _scans[index] = scan;
      _sortScans();
      notifyListeners();
    }
  }

  /// Scans grouped by date label (newest-relative, then calendar).
  /// Pure computed property — no side effects.
  Map<String, List<ScanModel>> get groupedScans {
    if (_groupedScansCache != null) {
      return _groupedScansCache!;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final result = <String, List<ScanModel>>{};

    for (final scan in _scans) {
      final localSortDate = (scan.scanContentUpdatedAt ?? scan.createdAt).toLocal();
      final day = DateTime(
        localSortDate.year,
        localSortDate.month,
        localSortDate.day,
      );
      final diffDays = today.difference(day).inDays;

      final String label;
      if (day == today) {
        label = 'Today';
      } else if (day == yesterday) {
        label = 'Yesterday';
      } else if (diffDays >= 2 && diffDays <= 6) {
        label = DateFormat('EEEE').format(localSortDate);
      } else if (diffDays >= 7 && diffDays <= 13) {
        label = 'Last week';
      } else if (localSortDate.year == today.year) {
        label = DateFormat('MMMM d').format(localSortDate);
      } else {
        label = DateFormat('MMMM d, y').format(localSortDate);
      }
      result.putIfAbsent(label, () => []).add(scan);
    }

    _groupedScansCache = result;
    return result;
  }

  Future<void> _triggerAutoUploads(List<ScanModel> scansToUpload) async {
    for (final scan in scansToUpload) {
      if (scan.scanContentUpdatedAt != null) {
        if (scan.lastBackedUpAt == null || scan.scanContentUpdatedAt!.isAfter(scan.lastBackedUpAt!)) {
          if (isScanLocal(scan.id)) {
            await SyncHelper.autoStartUpload(scan);
          }
        }
      }
    }
  }

  Future<void> _triggerAutoDownloads() async {
    final topScans = _scans.take(AppConstants.autoDownloadLimit).toList();
    for (final scan in topScans) {
      if (scan.scanGdBackupId != null) {
        if (!isScanLocal(scan.id)) {
          await SyncHelper.autoStartDownload(scan);
        }
      }
    }
  }

  void _sortScans() {
    _scans.sort((a, b) {
      final aDate = a.scanContentUpdatedAt ?? a.createdAt;
      final bDate = b.scanContentUpdatedAt ?? b.createdAt;
      return bDate.compareTo(aDate);
    });
    _invalidateGroupCache();
  }

  /// Fetch OCR text for a specific page.
  Future<String?> fetchOcrText(String scanId, String imageName) async {
    try {
      return await RetryUtils.withRetry(() => _repo.fetchOcrText(scanId, imageName));
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to fetch OCR text: $_error');
      notifyListeners();
      return null;
    }
  }
}
