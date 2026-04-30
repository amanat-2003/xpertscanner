import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../../../core/models/scan_model.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/isolate_helper.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/thumbnail_generator.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/constants/app_constants.dart';
import '../repository/scanner_repository.dart';

/// Manages the in-memory state for a scan session:
/// scanned image paths, scan name, target folder, and save operations.
class ScannerProvider extends ChangeNotifier {
  final ScannerRepository _repo;

  ScannerProvider(this._repo);

  // ── Scanned page paths (staging area) ──
  List<String> _imagePaths = [];
  List<String> get imagePaths => List.unmodifiable(_imagePaths);
  int get pageCount => _imagePaths.length;

  // ── Scan metadata ──
  String _scanName = '';
  String get scanName => _scanName;

  /// Folder name inside file_system/ (null = root).
  String? _targetFolder;
  String? get targetFolder => _targetFolder;

  // ── Loading / progress ──
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// True from the moment the user taps the scanner FAB until either the
  /// Edit Scan page is on screen or the launch fails. Used by the shell to
  /// render a full-screen overlay so the user never sees the bare MainShell
  /// flash between scanner-dismiss and Edit-Scan-push.
  bool _isLaunchingScanner = false;
  bool get isLaunchingScanner => _isLaunchingScanner;

  String? _error;
  String? get error => _error;

  /// When non-null, [saveScan] will update this existing scan's row
  /// instead of inserting a new one. Set by [loadExistingScan].
  ScanModel? _editingScan;
  ScanModel? get editingScan => _editingScan;
  bool get isEditingExisting => _editingScan != null;

  /// Handle to a running PDF isolate (for cancellation).
  CancellableIsolate<String>? _pdfIsolate;

  // ── Actions ──

  /// Initial scan: launch scanner and populate image list.
  Future<void> startScan() async {
    _isLaunchingScanner = true;
    _isLoading = true;
    _error = null;
    _editingScan = null;
    notifyListeners();

    try {
      final paths = await _repo.scanDocuments();
      _imagePaths = paths;
      // Default scan name based on timestamp.
      _scanName =
          'Scan ${DateTime.now().day}-${DateTime.now().month}-${DateTime.now().year} '
          '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Called by the shell once the Edit Scan page has been pushed (or the
  /// scan was cancelled / failed). Releases the launch overlay.
  void clearLaunchingFlag() {
    if (!_isLaunchingScanner) return;
    _isLaunchingScanner = false;
    notifyListeners();
  }

  /// Hydrate the staging area from an existing [ScanModel] for the
  /// "Edit Scan" flow. Loads the on-disk image paths, scan name, and
  /// folder so the user lands directly on the editable list (no more
  /// "No pages scanned" empty state).
  Future<void> loadExistingScan(ScanModel scan) async {
    final appDoc = await FileUtils.appDocDir;
    final scanDir = '${appDoc.path}/${scan.scanPath}';

    _editingScan = scan;
    _imagePaths = scan.pageNamesInOrder
        .map((name) => '$scanDir/$name')
        .where((p) => File(p).existsSync())
        .toList();
    _scanName = scan.scanName;
    _targetFolder = scan.folderName;
    _isLoading = false;
    _error = null;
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
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Remove a single page by index.
  Future<void> removePage(int index) async {
    if (index < 0 || index >= _imagePaths.length) return;
    final path = _imagePaths.removeAt(index);
    // Delete the physical file from staging.
    final file = File(path);
    if (file.existsSync()) await file.delete();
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
    notifyListeners();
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

  /// Save the scan. Returns metadata for new scans, or an updated
  /// [ScanModel] (wrapped under `'updated_scan'`) when editing an existing
  /// one. Returns null on cancel or failure.
  Future<Map<String, dynamic>?> saveScan(CompressionLevel level) async {
    if (_imagePaths.isEmpty) return null;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fsDir = await FileUtils.fileSystemDir;
      final String destPath;
      final String scanId;
      final String relativePath;
      List<String> finalImagePaths;
      List<String> pageNames;

      if (_editingScan != null) {
        // ── Editing path: images already live at scan_path on disk ──
        scanId = _editingScan!.id;
        relativePath = _editingScan!.scanPath;
        destPath = '${fsDir.parent.path}/$relativePath';
        // Use the in-memory image-paths order (the user may have deleted
        // pages already). Derive page names from filenames.
        finalImagePaths = List<String>.from(_imagePaths);
        pageNames = finalImagePaths
            .map((p) => p.split(Platform.pathSeparator).last.split('/').last)
            .toList();
      } else {
        // ── New scan path: move staging images into file_system/ ──
        scanId = UuidGenerator.generate();
        destPath = _targetFolder != null
            ? '${fsDir.path}/$_targetFolder/$scanId'
            : '${fsDir.path}/$scanId';
        await FileUtils.ensureDir(destPath);

        pageNames = <String>[];
        for (int i = 0; i < _imagePaths.length; i++) {
          final source = File(_imagePaths[i]);
          final fileName = source.uri.pathSegments.last;
          await FileUtils.moveFile(source.path, '$destPath/$fileName');
          pageNames.add(fileName);
        }
        finalImagePaths = pageNames.map((name) => '$destPath/$name').toList();
        relativePath = _targetFolder != null
            ? '${AppConstants.fileSystemDir}/$_targetFolder/$scanId'
            : '${AppConstants.fileSystemDir}/$scanId';
      }

      // Pre-compress images (skipped for `original` level).
      List<String> pdfInputPaths = finalImagePaths;
      if (level != CompressionLevel.original) {
        pdfInputPaths = await _compressImages(finalImagePaths, destPath, level);
      }

      // Generate PDF in a cancellable isolate.
      _pdfIsolate = await PdfGenerator.generate(
        imagePaths: pdfInputPaths,
        level: level,
        outputDir: destPath,
      );

      final result = await _pdfIsolate!.result;

      // Clean up compression-temp files.
      if (level != CompressionLevel.original) {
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

      // Delete the previous PDF file when editing (we just wrote a fresh
      // one with a new timestamped name).
      if (_editingScan != null && _editingScan!.pdfFilename != null) {
        final oldPdf = File(
          '$destPath/${AppConstants.pdfSubDir}/${_editingScan!.pdfFilename}',
        );
        if (oldPdf.existsSync() && oldPdf.path != result.data) {
          await oldPdf.delete();
        }
      }

      // Regenerate thumbnails (always — even for editing, since the page
      // set may have changed).
      await ThumbnailGenerator.generate(
        scanDir: destPath,
        imagePaths: finalImagePaths,
      );

      // Clean up staging area only for new scans.
      if (_editingScan == null) {
        await FileUtils.clearTempScannedImages();
      }

      final pdfFilename = result.data!.split('/').last;

      final metadata = {
        'scan_id': scanId,
        'scan_name': _scanName,
        'scan_path': relativePath,
        'folder_name': _targetFolder,
        'no_of_pages': pageNames.length,
        'page_names_in_order': pageNames,
        'pdf_filename': pdfFilename,
        'is_edit': _editingScan != null,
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

  /// Compress images before PDF generation (runs on main thread since
  /// flutter_image_compress requires platform channels).
  Future<List<String>> _compressImages(
    List<String> paths,
    String destDir,
    CompressionLevel level,
  ) async {
    final quality = level.jpegQuality ?? 90;
    final maxDim = level.maxDimension ?? 4096;

    final compressed = <String>[];
    for (final path in paths) {
      final fileName = path.split('/').last;
      final outPath = '$destDir/_compressed_tmp_$fileName';
      final result = await FlutterImageCompress.compressAndGetFile(
        path,
        outPath,
        quality: quality,
        minWidth: maxDim,
        minHeight: maxDim,
      );
      compressed.add(result?.path ?? path);
    }
    return compressed;
  }

  void _resetState() {
    _imagePaths = [];
    _scanName = '';
    _targetFolder = null;
    _isLoading = false;
    _error = null;
    _pdfIsolate = null;
    _editingScan = null;
  }

  @override
  void dispose() {
    _pdfIsolate?.cancel();
    super.dispose();
  }
}
