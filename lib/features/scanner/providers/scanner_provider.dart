import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/isolate_helper.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/thumbnail_generator.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/constants/app_constants.dart';
import '../../library/models/scan_model.dart';
import '../../library/repository/scan_repository.dart';
import '../repository/scanner_repository.dart';

/// Manages the in-memory state for a scan session:
/// scanned image paths, scan name, target folder, and save operations.
///
/// Holds two repositories — [ScannerRepository] for the native scanner
/// integration, and [ScanRepository] for in-place updates of an existing
/// scan when the user edits one from the library.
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

  /// Folder name inside file_system/ (null = root).
  String? _targetFolder;
  String? get targetFolder => _targetFolder;

  // ── Edit-existing-scan state ──
  /// When non-null, [saveScan] updates the existing scan in place instead of
  /// creating a new one. Phase 5 implements the in-place save branch.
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
    final appDoc = await FileUtils.appDocDir;
    final scanDir = '${appDoc.path}/${scan.scanPath}';
    _imagePaths = scan.pageNamesInOrder
        .map((name) => '$scanDir/$name')
        .toList();
    _scanName = scan.scanName;
    _targetFolder = scan.folderName;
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
  /// updates Supabase so partial edits survive an early exit.
  Future<void> removePage(int index) async {
    if (index < 0 || index >= _imagePaths.length) return;
    final path = _imagePaths.removeAt(index);
    final file = File(path);
    if (file.existsSync()) await file.delete();
    await _persistPageOrderIfEditing();
    notifyListeners();
  }

  /// Remove multiple pages by indices (sorted descending to preserve order).
  Future<void> removePages(List<int> indices) async {
    final sorted = indices.toList()..sort((a, b) => b.compareTo(a));
    for (final i in sorted) {
      if (i >= 0 && i < _imagePaths.length) {
        final path = _imagePaths.removeAt(i);
        final file = File(path);
        if (file.existsSync()) await file.delete();
      }
    }
    await _persistPageOrderIfEditing();
    notifyListeners();
  }

  /// When in edit mode, push the new pageNamesInOrder + count to Supabase
  /// immediately so a per-page delete is durable even if the user backs out.
  Future<void> _persistPageOrderIfEditing() async {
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

  void setTargetFolder(String? folder) {
    _targetFolder = folder;
    notifyListeners();
  }

  /// Discard the entire scan — delete all staging images.
  Future<void> discardScan() async {
    await FileUtils.clearTempScannedImages();
    _resetState();
    notifyListeners();
  }

  /// Save the scan. Branches on whether this is a new scan or an in-place
  /// edit ([_editingScan] non-null).
  ///
  /// New scan → returns a metadata map for [LibraryProvider.insertScan].
  /// Edit    → returns the updated [ScanModel] (callers update the library
  /// in place via [LibraryProvider.updateScan]) wrapped in `{'updatedScan': ...}`.
  /// Returns null if cancelled or failed.
  Future<Map<String, dynamic>?> saveScan(PdfQuality quality) async {
    if (_imagePaths.isEmpty) return null;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fsDir = await FileUtils.fileSystemDir;
      final isEdit = _editingScan != null;

      // Resolve destination: existing UUID dir for edits, new UUID for new scans.
      final scanId = isEdit ? _editingScan!.id : UuidGenerator.generate();
      final destPath = _targetFolder != null
          ? '${fsDir.path}/$_targetFolder/$scanId'
          : '${fsDir.path}/$scanId';

      await FileUtils.ensureDir(destPath);

      // ── Stage images at destPath ──
      final pageNames = <String>[];
      if (isEdit) {
        // Already on disk at scanPath — assume _imagePaths point to the same
        // dir as destPath (they should, since loadExistingScan resolves there
        // and folder/name didn't change here). Just collect filenames.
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

      final finalImagePaths = pageNames
          .map((name) => '$destPath/$name')
          .toList();

      // ── Pre-compress images for non-Max quality levels ──
      // flutter_image_compress requires platform channels (no isolate).
      List<String> pdfInputPaths = finalImagePaths;
      if (quality.isCompressed) {
        pdfInputPaths = await _compressImages(
          finalImagePaths,
          destPath,
          quality,
        );
      }

      // ── Generate PDF in cancellable isolate ──
      _pdfIsolate = await PdfGenerator.generate(
        imagePaths: pdfInputPaths,
        quality: quality,
        outputDir: destPath,
      );

      final result = await _pdfIsolate!.result;

      // Clean up compressed temp files if we created them.
      if (quality.isCompressed) {
        for (final p in pdfInputPaths) {
          if (p.contains('_compressed_tmp')) {
            final f = File(p);
            if (f.existsSync()) await f.delete();
          }
        }
      }

      if (!result.isSuccess) {
        _error = result.error;
        _isLoading = false;
        notifyListeners();
        return null;
      }

      // When editing, delete the previous PDF so the directory only contains
      // the latest output (we don't want stale _original/_compressed files).
      if (isEdit && _editingScan!.pdfFilename != null) {
        final old = File(
          '$destPath/${AppConstants.pdfSubDir}/${_editingScan!.pdfFilename}',
        );
        if (old.existsSync() && old.path != result.data) {
          await old.delete();
        }
      }

      // ── Regenerate thumbnails (delete old first) ──
      ThumbnailGenerator.clearExisting(destPath);
      try {
        final thumbIsolate = await ThumbnailGenerator.generate(
          sourceImagePaths: finalImagePaths,
          outputDir: destPath,
        );
        await thumbIsolate.result;
      } catch (_) {
        // Non-fatal — ScanThumbnail widget falls back to full-size images.
      }

      if (!isEdit) await FileUtils.clearTempScannedImages();

      // Build relative path for Supabase storage.
      final relativePath = _targetFolder != null
          ? '${AppConstants.fileSystemDir}/$_targetFolder/$scanId'
          : '${AppConstants.fileSystemDir}/$scanId';

      final pdfFilename = result.data!.split('/').last;

      if (isEdit) {
        // ── In-place update path: persist via ScanRepository, return model ──
        final updated = _editingScan!.copyWith(
          scanName: _scanName,
          scanPath: relativePath,
          folderName: _targetFolder,
          noOfPages: pageNames.length,
          pageNamesInOrder: pageNames,
          pdfFilename: pdfFilename,
        );
        await _scanRepo.updateScan(updated);

        _resetState();
        notifyListeners();
        return {'updatedScan': updated};
      }

      // ── New scan path: return raw metadata for library insertion ──
      final metadata = {
        'scan_id': scanId,
        'scan_name': _scanName,
        'scan_path': relativePath,
        'folder_name': _targetFolder,
        'no_of_pages': pageNames.length,
        'page_names_in_order': pageNames,
        'pdf_filename': pdfFilename,
      };

      _resetState();
      notifyListeners();
      return metadata;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Cancel an in-progress PDF generation.
  void cancelPdfGeneration() {
    _pdfIsolate?.cancel();
    _pdfIsolate = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Compress images before PDF generation. Runs on the main thread since
  /// flutter_image_compress relies on platform channels (no isolate support).
  /// Quality + min-dimension are derived from the [PdfQuality] enum.
  Future<List<String>> _compressImages(
    List<String> paths,
    String destDir,
    PdfQuality quality,
  ) async {
    final compressed = <String>[];
    for (final path in paths) {
      final fileName = path.split('/').last;
      final outPath = '$destDir/_compressed_tmp_$fileName';
      final result = await FlutterImageCompress.compressAndGetFile(
        path,
        outPath,
        quality: quality.jpegQuality,
        minWidth: quality.minDimension,
        minHeight: quality.minDimension,
      );
      compressed.add(result?.path ?? path);
    }
    return compressed;
  }

  void _resetState() {
    _imagePaths = [];
    _scanName = '';
    _targetFolder = null;
    _editingScan = null;
    _isLoading = false;
    _error = null;
    _pdfIsolate = null;
  }

  @override
  void dispose() {
    _pdfIsolate?.cancel();
    super.dispose();
  }
}
