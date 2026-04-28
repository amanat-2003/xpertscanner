import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/isolate_helper.dart';
import '../../../core/utils/pdf_generator.dart';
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

  /// Save the scan: move images to file_system, generate PDF, return scan metadata.
  ///
  /// Returns a map with keys: scan_id, scan_path, pdf_path, page_names_in_order.
  /// Returns null if cancelled or failed.
  Future<Map<String, dynamic>?> saveScan(PdfQuality quality) async {
    if (_imagePaths.isEmpty) return null;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final scanId = UuidGenerator.generate();
      final fsDir = await FileUtils.fileSystemDir;

      // Build destination path.
      final destPath = _targetFolder != null
          ? '${fsDir.path}/$_targetFolder/$scanId'
          : '${fsDir.path}/$scanId';

      await FileUtils.ensureDir(destPath);

      // Move images from staging to destination.
      final pageNames = <String>[];
      for (int i = 0; i < _imagePaths.length; i++) {
        final source = File(_imagePaths[i]);
        final fileName = source.uri.pathSegments.last;
        await FileUtils.moveFile(source.path, '$destPath/$fileName');
        pageNames.add(fileName);
      }

      // Build the final image paths list for PDF generation.
      final finalImagePaths = pageNames
          .map((name) => '$destPath/$name')
          .toList();

      // Compress images if needed BEFORE sending to isolate
      // (flutter_image_compress needs platform channels).
      List<String> pdfInputPaths = finalImagePaths;
      if (quality == PdfQuality.compressed) {
        pdfInputPaths = await _compressImages(finalImagePaths, destPath);
      }

      // Generate PDF in a cancellable isolate.
      _pdfIsolate = await PdfGenerator.generate(
        imagePaths: pdfInputPaths,
        quality: quality,
        outputDir: destPath,
      );

      final result = await _pdfIsolate!.result;

      // Clean up compressed temp files if we created them.
      if (quality == PdfQuality.compressed) {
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

      // Clean up staging area.
      await FileUtils.clearTempScannedImages();

      // Build relative path for Supabase storage.
      final relativePath = _targetFolder != null
          ? '${AppConstants.fileSystemDir}/$_targetFolder/$scanId'
          : '${AppConstants.fileSystemDir}/$scanId';

      final pdfFilename = result.data!.split('/').last;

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

  /// Compress images before PDF generation (runs on main thread since
  /// flutter_image_compress requires platform channels).
  Future<List<String>> _compressImages(
    List<String> paths,
    String destDir,
  ) async {
    final compressed = <String>[];
    for (final path in paths) {
      final fileName = path.split('/').last;
      final outPath = '$destDir/_compressed_tmp_$fileName';
      final result = await FlutterImageCompress.compressAndGetFile(
        path,
        outPath,
        quality: 60,
        minWidth: 1200,
        minHeight: 1600,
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
  }

  @override
  void dispose() {
    _pdfIsolate?.cancel();
    super.dispose();
  }
}
