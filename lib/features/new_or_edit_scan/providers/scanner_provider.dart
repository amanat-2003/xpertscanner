import 'package:flutter/material.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../repository/scanner_repository.dart';

class ScannerProvider extends ChangeNotifier {
  final ScannerRepository _repo;

  ScannerProvider(this._repo);

  // ── Scanned page paths (staging area or final dir when editing) ──
  List<String> _imagePaths = [];
  List<String> get imagePaths => List.unmodifiable(_imagePaths);
  int get pageCount => _imagePaths.length;

  // ── Scan metadata ──
  String _scanName = '';
  String get scanName => _scanName;

  /// Target folder id (null = root). Resolved to a name in the UI via
  /// FinderProvider.folderNameFor.
  String? _targetFolderId;
  String? get targetFolderId => _targetFolderId;

  // ── Loading / progress ──
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  // ── Actions ──

  /// Initial scan: launch scanner and populate image list.
  Future<void> startScan() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final paths = await _repo.scanDocuments();
      _imagePaths = paths;
      final now = DateTime.now();
      _scanName =
          'Scan ${now.day}-${now.month}-${now.year} '
          '${now.hour}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    } catch (e) {
      _error = e.toString();
      SnackbarUtils.showError(null, 'Failed to scan: $_error');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
