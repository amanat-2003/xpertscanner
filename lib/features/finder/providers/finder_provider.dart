import 'dart:io';
import 'package:flutter/material.dart';
import '../repository/finder_repository.dart';

/// Manages the state for the Finder tab — folder listing and navigation.
class FinderProvider extends ChangeNotifier {
  final FinderRepository _repo;

  FinderProvider(this._repo);

  // ── File-system contents ──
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
