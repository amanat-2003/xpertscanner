import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/error/global_error_handler.dart';
import '../../finder/data/folder_model.dart';
import '../../scanner/data/scanner_repository.dart';
import '../../scanner/services/temp_image_service.dart';
import '../data/edit_scan_repository.dart';
import '../utils/pdf_quality.dart';

/// In-flight Edit Scan state. Reset every time the user enters the screen
/// from the FAB so old runs don't leak.
class EditScanProvider extends ChangeNotifier {
  EditScanProvider({
    required EditScanRepository repository,
    required ScannerRepository scanner,
    required TempImageService tempImages,
  })  : _repository = repository,
        _scanner = scanner,
        _tempImages = tempImages;

  final EditScanRepository _repository;
  final ScannerRepository _scanner;
  final TempImageService _tempImages;

  List<String> _pages = const [];
  String _scanName = '';
  Folder? _targetFolder;
  PdfQuality _quality = PdfQuality.original;
  bool _saving = false;

  List<String> get pages => List.unmodifiable(_pages);
  String get scanName => _scanName;
  Folder? get targetFolder => _targetFolder;
  PdfQuality get quality => _quality;
  bool get saving => _saving;

  EditScanRepository get repository => _repository;

  /// Initialise from the paths returned by the scanner. Caller passes the
  /// staged-temp paths (already inside `temporary_scanned_images/`).
  void initialise({
    required List<String> initialPages,
    String suggestedName = '',
  }) {
    _pages = List.of(initialPages);
    _scanName = suggestedName.isEmpty ? _suggestNameFromTimestamp() : suggestedName;
    _targetFolder = null;
    _quality = PdfQuality.original;
    notifyListeners();
  }

  void setName(String value) {
    _scanName = value;
    // Don't notifyListeners on every keystroke — the form field owns its own state.
  }

  void setQuality(PdfQuality value) {
    if (_quality == value) return;
    _quality = value;
    notifyListeners();
  }

  void setTargetFolder(Folder? folder) {
    _targetFolder = folder;
    notifyListeners();
  }

  void reorderPages(int oldIndex, int newIndex) {
    final adjusted = newIndex > oldIndex ? newIndex - 1 : newIndex;
    final next = List<String>.from(_pages);
    final item = next.removeAt(oldIndex);
    next.insert(adjusted, item);
    _pages = next;
    notifyListeners();
  }

  Future<void> removePagesByIndex(Iterable<int> indices) async {
    final sorted = indices.toList()..sort((a, b) => b.compareTo(a));
    final next = List<String>.from(_pages);
    for (final idx in sorted) {
      if (idx < 0 || idx >= next.length) continue;
      final removed = next.removeAt(idx);
      await _tempImages.remove(removed);
    }
    _pages = next;
    notifyListeners();
  }

  Future<void> addPagesViaScanner() async {
    try {
      final additions = await _scanner.scan();
      if (additions.isEmpty) return;
      _pages = [..._pages, ...additions];
      notifyListeners();
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
    }
  }

  /// Discards the entire in-flight scan: deletes every staged file and clears
  /// state. Safe to call even if some files are already gone.
  Future<void> discard() async {
    for (final path in _pages) {
      await _tempImages.remove(path);
    }
    _pages = const [];
    _scanName = '';
    _targetFolder = null;
    notifyListeners();
  }

  /// Persist the scan. Returns an [EditScanSaveResult] (so the caller can
  /// kick off the cancellable PDF isolate) or null on failure.
  Future<EditScanSaveResult?> save() async {
    if (_saving) return null;
    _saving = true;
    notifyListeners();
    try {
      return await _repository.save(
        scanName: _scanName.trim(),
        orderedTempPaths: _pages,
        quality: _quality,
        folderId: _targetFolder?.folderId,
        folderDisplayName: _targetFolder?.displayName,
      );
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      return null;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  String _suggestNameFromTimestamp() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return 'Scan ${now.year}-$m-$d';
  }

  /// Returns the absolute path for a page index, used by thumbnail widgets.
  String? pagePathAt(int index) {
    if (index < 0 || index >= _pages.length) return null;
    return _pages[index];
  }

  /// Quick existence check used by some widgets to fall back to placeholders.
  Future<bool> pageExists(int index) async {
    final path = pagePathAt(index);
    if (path == null) return false;
    return File(path).exists();
  }
}
