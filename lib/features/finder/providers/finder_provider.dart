import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../repository/finder_repository.dart';

/// Display mode for the Finder grid.
enum FinderViewMode { gallery, list }

/// Manages the state for the Finder tab — folder listing and navigation.
class FinderProvider extends ChangeNotifier {
  final FinderRepository _repo;

  FinderProvider(this._repo) {
    _loadViewMode();
  }

  static const _viewModeKey = 'finder_view_mode';

  // ── File-system contents ──
  List<Directory> _folders = [];
  List<Directory> get folders => _folders;

  List<Directory> _scanDirs = [];
  List<Directory> get scanDirs => _scanDirs;

  // ── Folder names from Supabase (for picker dialogs) ──
  List<String> _folderNames = [];
  List<String> get folderNames => _folderNames;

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

  /// Load the root file_system/ directory contents.
  Future<void> loadFileSystem() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final contents = await _repo.listFileSystemRoot();
      _folders = contents['folders'] ?? [];
      _scanDirs = contents['scanDirs'] ?? [];
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Load just the scan directories inside a custom folder (for FolderViewPage).
  Future<List<Directory>> listFolderScans(String folderName) async {
    final folders = _folders;
    final match = folders.where((f) => f.path.split('/').last == folderName);
    if (match.isEmpty) return [];
    return _repo.listFolderContents(match.first.path);
  }

  /// Load folder names from Supabase (for folder picker).
  Future<void> loadFolders() async {
    try {
      _folderNames = await _repo.fetchFolderNames();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  /// Create a new custom folder.
  Future<void> createFolder(String name) async {
    await _repo.createFolder(name);
    _folderNames.add(name);
    await loadFileSystem();
  }

  /// Delete a folder (optionally moving contents to root first).
  Future<void> deleteFolder(
    String name, {
    bool moveContentsToRoot = false,
  }) async {
    await _repo.deleteFolder(name, moveContentsToRoot: moveContentsToRoot);
    _folderNames.remove(name);
    await loadFileSystem();
  }

  /// Rename a folder.
  Future<void> renameFolder(String oldName, String newName) async {
    await _repo.renameFolder(oldName, newName);
    final idx = _folderNames.indexOf(oldName);
    if (idx != -1) _folderNames[idx] = newName;
    await loadFileSystem();
  }
}
