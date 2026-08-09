import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/folder_model.dart';
import '../repository/finder_repository.dart';
import '../../library/models/scan_model.dart';
import '../../library/repository/library_repository.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/utils/retry_utils.dart';

/// Display mode for the Finder grid.
enum FinderViewMode { gallery, list }

/// State for the Finder tab. Folders come from Supabase (the only source
/// of truth — we no longer inspect the disk for browsing); scans come
/// from LibraryProvider. The disk is purely image storage now.
class FinderProvider extends ChangeNotifier {
  final FinderRepository _repo;
  final LibraryRepository _libraryRepo;

  FinderProvider(this._repo, this._libraryRepo) {
    _loadViewMode();
  }

  static const _viewModeKey = 'finder_view_mode';

  // ── Folders (Supabase-backed) ──
  List<FolderModel> _folders = [];
  List<FolderModel> get folders => List.unmodifiable(_folders);

  // ── View mode (persisted) ──
  FinderViewMode _viewMode = FinderViewMode.list;
  FinderViewMode get viewMode => _viewMode;

  // ── Scans cache by folder (null key = root) ──
  final Map<String?, List<ScanModel>> _scansByFolder = {};

  List<ScanModel> getScans(String? folderId) {
    return _scansByFolder[folderId] ?? [];
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> _loadViewMode() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_viewModeKey);
    if (stored == FinderViewMode.gallery.name) {
      _viewMode = FinderViewMode.gallery;
      notifyListeners();
    }
  }

  Future<void> toggleViewMode() async {
    _viewMode = _viewMode == FinderViewMode.gallery
        ? FinderViewMode.list
        : FinderViewMode.gallery;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_viewModeKey, _viewMode.name);
  }

  /// Resolve a folder id to its display name. Returns null for root
  /// (folderId == null) and for ids that don't match a loaded folder
  /// (treated as root for safety).
  String? folderNameFor(String? folderId) {
    if (folderId == null) return null;
    for (final f in _folders) {
      if (f.id == folderId) return f.folderName;
    }
    return null;
  }

  /// Load all folders for the current user from Supabase.
  Future<void> loadFolders() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _folders = await RetryUtils.withRetry(() => _repo.fetchFolders());
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to load folders: $_error');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Create a folder, append to local list, return the new model so the
  /// caller (e.g. folder picker) can reference its id immediately.
  Future<FolderModel> createFolder(String name) async {
    try {
      final folder = await RetryUtils.withRetry(() => _repo.createFolder(name));
      _folders = [..._folders, folder];
      notifyListeners();
      return folder;
    } catch (e) {
      SnackbarUtils.showError(null, 'Failed to create folder: $e');
      rethrow;
    }
  }

  /// Delete a folder (optionally moving contents to root via FK SET NULL).
  Future<void> deleteFolder(
    String folderId, {
    bool moveContentsToRoot = false,
  }) async {
    try {
      await RetryUtils.withRetry(() => _repo.deleteFolder(folderId, moveContentsToRoot: moveContentsToRoot));
      _folders = _folders.where((f) => f.id != folderId).toList();
      notifyListeners();
    } catch (e) {
      SnackbarUtils.showError(null, 'Failed to delete folder: $e');
      rethrow;
    }
  }

  /// Rename a folder. Single DB update — scans don't need any patching.
  Future<void> renameFolder(String folderId, String newName) async {
    try {
      final updated = await RetryUtils.withRetry(() => _repo.renameFolder(folderId, newName));
      _folders = _folders
          .map((f) => f.id == folderId ? updated : f)
          .toList();
      notifyListeners();
    } catch (e) {
      SnackbarUtils.showError(null, 'Failed to rename folder: $e');
      rethrow;
    }
  }

  // ── Scan State Management for Finder ──

  /// Load all scans for a specific folder without pagination.
  Future<void> loadScansForFolder(String? folderId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final scans = await RetryUtils.withRetry(() => _libraryRepo.fetchScansForFolder(folderId));
      _scansByFolder[folderId] = scans;
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to load folder contents: $_error');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void updateScanInMemory(ScanModel scan) {
    final folderId = scan.folderId;
    if (_scansByFolder.containsKey(folderId)) {
      final list = _scansByFolder[folderId]!;
      final idx = list.indexWhere((s) => s.id == scan.id);
      if (idx != -1) {
        list[idx] = scan;
        _sortScans(folderId);
        notifyListeners();
      }
    }
  }

  void removeScan(String scanId) {
    for (final folderId in _scansByFolder.keys) {
      final list = _scansByFolder[folderId]!;
      final idx = list.indexWhere((s) => s.id == scanId);
      if (idx != -1) {
        list.removeAt(idx);
        notifyListeners();
        return; // assuming a scan can only be in one place
      }
    }
  }

  void addScanInMemory(ScanModel scan) {
    final folderId = scan.folderId;
    if (_scansByFolder.containsKey(folderId)) {
      _scansByFolder[folderId]!.insert(0, scan);
      _sortScans(folderId);
      notifyListeners();
    }
  }

  void _sortScans(String? folderId) {
    final list = _scansByFolder[folderId];
    if (list != null) {
      list.sort((a, b) {
        final aDate = a.scanContentUpdatedAt ?? a.createdAt;
        final bDate = b.scanContentUpdatedAt ?? b.createdAt;
        return bDate.compareTo(aDate);
      });
    }
  }
}
