import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/folder_model.dart';
import '../repository/finder_repository.dart';

/// Display mode for the Finder grid.
enum FinderViewMode { gallery, list }

/// State for the Finder tab. Folders come from Supabase (the only source
/// of truth — we no longer inspect the disk for browsing); scans come
/// from LibraryProvider. The disk is purely image storage now.
class FinderProvider extends ChangeNotifier {
  final FinderRepository _repo;

  FinderProvider(this._repo) {
    _loadViewMode();
  }

  static const _viewModeKey = 'finder_view_mode';

  // ── Folders (Supabase-backed) ──
  List<FolderModel> _folders = [];
  List<FolderModel> get folders => List.unmodifiable(_folders);

  // ── View mode (persisted) ──
  FinderViewMode _viewMode = FinderViewMode.list;
  FinderViewMode get viewMode => _viewMode;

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
      _folders = await _repo.fetchFolders();
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Create a folder, append to local list, return the new model so the
  /// caller (e.g. folder picker) can reference its id immediately.
  Future<FolderModel> createFolder(String name) async {
    final folder = await _repo.createFolder(name);
    _folders = [..._folders, folder];
    notifyListeners();
    return folder;
  }

  /// Delete a folder (optionally moving contents to root via FK SET NULL).
  Future<void> deleteFolder(
    String folderId, {
    bool moveContentsToRoot = false,
  }) async {
    await _repo.deleteFolder(folderId, moveContentsToRoot: moveContentsToRoot);
    _folders = _folders.where((f) => f.id != folderId).toList();
    notifyListeners();
  }

  /// Rename a folder. Single DB update — scans don't need any patching.
  Future<void> renameFolder(String folderId, String newName) async {
    final updated = await _repo.renameFolder(folderId, newName);
    _folders = _folders
        .map((f) => f.id == folderId ? updated : f)
        .toList();
    notifyListeners();
  }
}
