import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../repository/finder_repository.dart';

/// Display mode for Finder listings (root + folder view).
enum FinderViewMode { grid, list }

/// Manages the state for the Finder tab — folder listing and navigation.
class FinderProvider extends ChangeNotifier {
  final FinderRepository _repo;

  FinderProvider(this._repo) {
    _restoreViewMode();
  }

  // ── File-system contents (root) ──
  List<Directory> _folders = [];
  List<Directory> get folders => _folders;

  List<Directory> _scanDirs = [];
  List<Directory> get scanDirs => _scanDirs;

  // ── Folder names from Supabase (for picker dialogs) ──
  List<String> _folderNames = [];
  List<String> get folderNames => _folderNames;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  // ── View mode (persisted) ──
  static const _prefsViewModeKey = 'finder_view_mode';
  FinderViewMode _viewMode = FinderViewMode.grid;
  FinderViewMode get viewMode => _viewMode;

  Future<void> _restoreViewMode() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_prefsViewModeKey);
    if (idx == null) return;
    final values = FinderViewMode.values;
    if (idx < 0 || idx >= values.length) return;
    _viewMode = values[idx];
    notifyListeners();
  }

  Future<void> toggleViewMode() async {
    _viewMode = _viewMode == FinderViewMode.grid
        ? FinderViewMode.list
        : FinderViewMode.grid;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsViewModeKey, _viewMode.index);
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

  /// List scan sub-directories inside a custom folder.
  Future<List<Directory>> listScansInFolder(String folderName) async {
    return _repo.listFolderContents(folderName);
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
    await loadFileSystem(); // Refresh directory listing.
  }

  /// Delete an empty folder.
  Future<void> deleteFolder(String name) async {
    await _repo.deleteFolder(name);
    _folderNames.remove(name);
    await loadFileSystem();
  }
}
