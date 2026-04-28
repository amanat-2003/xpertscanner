import 'package:flutter/foundation.dart';

import '../../../core/error/global_error_handler.dart';
import '../../library/data/scan_model.dart';
import '../data/finder_entry.dart';
import '../data/finder_repository.dart';
import '../data/folder_model.dart';

/// Holds the current Finder view state — root folders + root scans, plus
/// per-folder fetches.
class FinderProvider extends ChangeNotifier {
  FinderProvider({required FinderRepository repository})
      : _repository = repository;

  final FinderRepository _repository;
  List<Folder> _folders = const [];
  List<Scan> _rootScans = const [];
  bool _loading = false;
  bool _initialised = false;

  List<Folder> get folders => _folders;
  List<Scan> get rootScans => _rootScans;
  bool get loading => _loading;
  bool get initialised => _initialised;

  /// Combined Folder + root-Scan entries, sorted: folders first (alpha),
  /// scans second (most recent first).
  List<FinderEntry> rootEntries() {
    final folderEntries = _folders
        .map((f) => FolderFinderEntry(folder: f, scanCount: 0))
        .toList()
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    final scanEntries = _rootScans.map((s) => ScanFinderEntry(scan: s)).toList()
      ..sort((a, b) => b.sortTimestamp.compareTo(a.sortTimestamp));
    return [...folderEntries, ...scanEntries];
  }

  Future<void> refreshRoot() async {
    _loading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.listFolders(),
        _repository.listScansAtRoot(),
      ]);
      _folders = results[0] as List<Folder>;
      _rootScans = results[1] as List<Scan>;
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
    } finally {
      _loading = false;
      _initialised = true;
      notifyListeners();
    }
  }

  Future<List<Scan>> fetchScansInFolder(String folderId) async {
    try {
      return await _repository.listScansInFolder(folderId);
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      return const [];
    }
  }

  Future<Folder?> createFolder(String displayName) async {
    try {
      final folder = await _repository.createFolder(displayName);
      _folders = [..._folders, folder];
      notifyListeners();
      return folder;
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      return null;
    }
  }

  Future<bool> deleteFolder(Folder folder) async {
    try {
      await _repository.deleteFolder(folder);
      _folders = _folders.where((f) => f.folderId != folder.folderId).toList();
      notifyListeners();
      return true;
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      return false;
    }
  }

  Folder? folderById(String id) {
    for (final f in _folders) {
      if (f.folderId == id) return f;
    }
    return null;
  }
}
