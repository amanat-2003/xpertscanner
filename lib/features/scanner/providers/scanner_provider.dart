import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/isolate_helper.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/thumbnail_generator.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../library/repository/scan_repository.dart';
import '../repository/scanner_repository.dart';

/// Manages the in-memory state for a scan session:
/// scanned image paths, scan name, target folder, and save operations.
///
/// Holds two repositories — [ScannerRepository] for the native scanner
/// integration, and [ScanRepository] for incremental DB sync while editing an
/// existing scan (e.g. page deletes). Full save for edits persists via
/// [LibraryProvider.updateScan] after [saveScan] returns.
class ScannerProvider extends ChangeNotifier {
  final ScannerRepository _repo;
  final ScanRepository _scanRepo;

  ScannerProvider(this._repo, this._scanRepo);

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

  // ── Edit-existing-scan state ──
  /// When non-null, [saveScan] runs the edit flow (same scan id and on-disk
  /// dir) rather than creating a new scan; the caller persists the row.
  ScanModel? _editingScan;
  ScanModel? get editingScan => _editingScan;
  bool get isEditingExisting => _editingScan != null;

  // ── Loading / progress ──
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  /// Handle to a running PDF isolate (for cancellation).
  CancellableIsolate<String>? _pdfIsolate;

  /// Set by [cancelPdfGeneration]; polled during compression to stop early.
  bool _cancelRequested = false;

  bool get wasCancelled => _cancelRequested;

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
      _isLoading = false;
      notifyListeners();
      rethrow;
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Hydrate state from an existing scan so the user can add/remove pages,
  /// rename, change folder, and re-save (in-place). Operates on the scan's
  /// final on-disk paths so per-page deletes are immediately persisted.
  Future<void> loadExistingScan(ScanModel scan) async {
    final scanDir = await FileUtils.scanDirPath(scan.id);
    _imagePaths = scan.pageNamesInOrder
        .map((name) => '$scanDir/$name')
        .toList();
    _scanName = scan.scanName;
    _targetFolderId = scan.folderId;
    _editingScan = scan;
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Add more pages from a subsequent scan.
  Future<void> addPages() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final newPaths = await _repo.scanAdditionalPages(_imagePaths.length);
      _imagePaths.addAll(newPaths);
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      rethrow;
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Remove a single page by index. When editing an existing scan, also
  /// updates Supabase, regenerates the thumbnail, and syncs [library] so
  /// Library/Finder cards reflect the change immediately.
  Future<void> removePage(int index, {LibraryProvider? library}) async {
    if (index < 0 || index >= _imagePaths.length) return;
    final path = _imagePaths.removeAt(index);
    final file = File(path);
    if (file.existsSync()) await file.delete();
    await _updateScanInDBifEditingScanMode();
    await _regenerateThumbnailInline();
    if (_editingScan != null) library?.syncScanInMemory(_editingScan!);
    notifyListeners();
  }

  /// Remove multiple pages by indices (sorted descending to preserve order).
  Future<void> removePages(List<int> indices, {LibraryProvider? library}) async {
    final sorted = indices.toList()..sort((a, b) => b.compareTo(a));
    for (final i in sorted) {
      if (i >= 0 && i < _imagePaths.length) {
        final path = _imagePaths.removeAt(i);
        final file = File(path);
        if (file.existsSync()) await file.delete();
      }
    }
    await _updateScanInDBifEditingScanMode();
    await _regenerateThumbnailInline();
    if (_editingScan != null) library?.syncScanInMemory(_editingScan!);
    notifyListeners();
  }

  /// Regenerate `thumb.jpg` from the current page list. Only runs when editing
  /// an existing scan; no-op for new scans (thumbnail written at save).
  /// Non-fatal — a missing thumbnail falls back to the full-size image.
  Future<void> _regenerateThumbnailInline() async {
    final scan = _editingScan;
    if (scan == null || _imagePaths.isEmpty) return;
    try {
      final scanDir = await FileUtils.scanDirPath(scan.id);
      ThumbnailGenerator.clearExisting(scanDir);
      final thumbIsolate = await ThumbnailGenerator.generate(
        sourceImagePath: _imagePaths.first,
        outputDir: scanDir,
      );
      await thumbIsolate.result;
    } catch (_) {
      // Non-fatal.
    }
  }

  /// When in edit mode, push the new pageNamesInOrder + count to Supabase
  /// immediately so a per-page delete is durable even if the user backs out.
  Future<void> _updateScanInDBifEditingScanMode() async {
    final scan = _editingScan;
    if (scan == null) return;
    final pageNames = _imagePaths.map((p) => p.split('/').last).toList();
    final updated = scan.copyWith(
      pageNamesInOrder: pageNames,
      noOfPages: pageNames.length,
    );
    try {
      await _scanRepo.updateScan(updated);
      _editingScan = updated;
    } catch (_) {
      // Non-fatal — the next full save will re-sync.
    }
  }

  void setScanName(String name) {
    _scanName = name;
    notifyListeners();
  }

  void setTargetFolderId(String? folderId) {
    _targetFolderId = folderId;
    notifyListeners();
  }

  /// Discard the entire scan — delete all staging images.
  Future<void> discardScan() async {
    await FileUtils.clearTempScannedImages();
    _resetState();
  }

  /// Save the scan. Branches on whether this is a new scan or an in-place
  /// edit ([_editingScan] non-null).
  ///
  /// New scan → returns a metadata map for [LibraryProvider.insertScan].
  /// Edit    → returns `{'updatedScan': ScanModel}` for the caller to pass to
  /// [LibraryProvider.updateScan] (single DB write — not done here).
  /// Returns null if cancelled or failed.
  ///
  /// [onStatusUpdate] receives human-readable progress strings during
  /// compression ("Compressing images (1 / N)") and assembly ("Generating PDF…").
  Future<Map<String, dynamic>?> saveScan(
    PdfQuality quality, {
    void Function(String status)? onStatusUpdate,
  }) async {
    if (_imagePaths.isEmpty) return null;

    _isLoading = true;
    _cancelRequested = false;
    _error = null;
    notifyListeners();

    try {
      final isEdit = _editingScan != null;
      final workspace = await _prepareSaveWorkspace(isEdit);
      final result = await _runSavePdfIsolate(
        workspace.finalImagePaths,
        quality,
        workspace.destPath,
        onStatusUpdate: onStatusUpdate,
      );

      if (!result.isSuccess) {
        if (!_cancelRequested) _error = result.error;
        _isLoading = false;
        notifyListeners();
        return null;
      }

      final newPdfPath = result.data!;
      await _deleteStalePdfIfEdit(
        isEdit: isEdit,
        destPath: workspace.destPath,
        newPdfPath: newPdfPath,
      );
      await _regenerateThumbnails(
        workspace.destPath,
        workspace.finalImagePaths,
      );

      if (!isEdit) await FileUtils.clearTempScannedImages();

      final pdfFilename = newPdfPath.split('/').last;

      if (isEdit) {
        return _completeEditSave(workspace.pageNames, pdfFilename);
      }
      return _completeNewSave(
        workspace.scanId,
        workspace.pageNames,
        pdfFilename,
      );
    } catch (e) {
      if (!_cancelRequested) _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Resolve scan id, ensure `file_system/<scanId>/`, move or collect page
  /// images, and build full paths for thumbnail / PDF source images.
  Future<
    ({
      String scanId,
      String destPath,
      List<String> pageNames,
      List<String> finalImagePaths,
    })
  >
  _prepareSaveWorkspace(bool isEdit) async {
    final scanId = isEdit ? _editingScan!.id : UuidGenerator.generate();
    final destPath = await FileUtils.scanDirPath(scanId);
    await FileUtils.ensureDir(destPath);

    final pageNames = <String>[];
    if (isEdit) {
      for (final p in _imagePaths) {
        pageNames.add(p.split('/').last);
      }
    } else {
      for (int i = 0; i < _imagePaths.length; i++) {
        final source = File(_imagePaths[i]);
        final fileName = source.uri.pathSegments.last;
        await FileUtils.moveFile(source.path, '$destPath/$fileName');
        pageNames.add(fileName);
      }
    }

    final finalImagePaths = pageNames.map((name) => '$destPath/$name').toList();

    return (
      scanId: scanId,
      destPath: destPath,
      pageNames: pageNames,
      finalImagePaths: finalImagePaths,
    );
  }

  Future<IsolateResult<String>> _runSavePdfIsolate(
    List<String> pdfInputPaths,
    PdfQuality quality,
    String destPath, {
    void Function(String status)? onStatusUpdate,
  }) async {
    _pdfIsolate = await PdfGenerator.generate(
      imagePaths: pdfInputPaths,
      quality: quality,
      outputDir: destPath,
      onCompressionProgress: onStatusUpdate == null
          ? null
          : (done, total) =>
              onStatusUpdate('Compressing images ($done / $total)'),
      isCancelled: () => _cancelRequested,
    );
    onStatusUpdate?.call('Generating PDF…');
    return _pdfIsolate!.result;
  }

  /// Remove previous PDF when editing so the scan dir has no stale outputs.
  Future<void> _deleteStalePdfIfEdit({
    required bool isEdit,
    required String destPath,
    required String newPdfPath,
  }) async {
    if (!isEdit) return;
    final previousName = _editingScan!.pdfFilename;
    if (previousName == null) return;
    final old = File('$destPath/${AppConstants.pdfSubDir}/$previousName');
    if (old.existsSync() && old.path != newPdfPath) {
      await old.delete();
    }
  }

  Future<void> _regenerateThumbnails(
    String destPath,
    List<String> finalImagePaths,
  ) async {
    if (finalImagePaths.isEmpty) return;
    ThumbnailGenerator.clearExisting(destPath);
    try {
      final thumbIsolate = await ThumbnailGenerator.generate(
        sourceImagePath: finalImagePaths.first,
        outputDir: destPath,
      );
      await thumbIsolate.result;
    } catch (_) {
      // Non-fatal — ScanThumbnail widget falls back to full-size images.
    }
  }

  /// Built directly (not via copyWith) because folderId can legitimately
  /// change to null here, which copyWith can't express without a sentinel.
  /// Does not call [ScanRepository.updateScan]; [LibraryProvider.updateScan]
  /// performs the persist after disk/PDF work completes.
  Map<String, dynamic> _completeEditSave(
    List<String> pageNames,
    String pdfFilename,
  ) {
    final original = _editingScan!;
    final updated = ScanModel(
      id: original.id,
      scanName: _scanName,
      userId: original.userId,
      folderId: _targetFolderId,
      noOfPages: pageNames.length,
      pageNamesInOrder: pageNames,
      pdfFilename: pdfFilename,
      createdAt: original.createdAt,
      updatedAt: DateTime.now(),
    );
    _clearSaveProgressState();
    return {'updatedScan': updated};
  }

  Future<Map<String, dynamic>> _completeNewSave(
    String scanId,
    List<String> pageNames,
    String pdfFilename,
  ) async {
    final metadata = {
      'scan_id': scanId,
      'scan_name': _scanName,
      'folder_id': _targetFolderId,
      'no_of_pages': pageNames.length,
      'page_names_in_order': pageNames,
      'pdf_filename': pdfFilename,
    };
    _clearSaveProgressState();
    return metadata;
  }

  /// Cancel an in-progress PDF generation.
  void cancelPdfGeneration() {
    _cancelRequested = true;
    _pdfIsolate?.cancel();
    _pdfIsolate = null;
    _isLoading = false;
    notifyListeners();
  }

  void _resetState() {
    _imagePaths = [];
    _scanName = '';
    _targetFolderId = null;
    _editingScan = null;
    _clearSaveProgressState();
  }

  /// After [saveScan] succeeds: clears loading, error, and PDF isolate handle
  /// only. Does not clear image paths, scan name, folder, or [_editingScan].
  void _clearSaveProgressState() {
    _isLoading = false;
    _error = null;
    _pdfIsolate = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _pdfIsolate?.cancel();
    super.dispose();
  }
}
