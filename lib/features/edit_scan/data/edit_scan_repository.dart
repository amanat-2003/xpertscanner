import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/constants/storage_paths.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/error/failure_mapper.dart';
import '../../../core/services/file_system_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../library/data/scan_model.dart';
import '../../library/data/scan_repository.dart';
import '../../pdf/data/pdf_repository.dart';
import '../../pdf/isolate/pdf_isolate_payload.dart';
import '../../pdf/utils/pdf_naming.dart';
import '../utils/pdf_quality.dart';

/// Coordinates the multi-step "save scan" operation:
///   (1) move staged temp images into the final folder,
///   (2) insert public.scans row,
///   (3) caller spawns PDF isolate via [pdfRepository] using [PdfJobPlan].
///
/// Step (3) is exposed as data-only output rather than executed here so the
/// loading dialog/provider on the UI side owns the cancellation lifecycle.
class EditScanRepository {
  EditScanRepository({
    required SupabaseService supabase,
    required FileSystemService fileSystem,
    required ScanRepository scans,
    required PdfRepository pdfs,
  })  : _supabase = supabase,
        _fs = fileSystem,
        _scans = scans,
        _pdfs = pdfs;

  final SupabaseService _supabase;
  final FileSystemService _fs;
  final ScanRepository _scans;
  // Exposed for callers that want to spawn the isolate themselves.
  // Kept here so the dependency tree stays in one place.
  // ignore: unused_field
  final PdfRepository _pdfs;

  PdfRepository get pdfs => _pdfs;

  /// Stages everything for the PDF isolate and inserts the scan row.
  /// Returns the persisted [Scan] and the [PdfIsolatePayload] the provider
  /// should hand to PdfRepository.spawnPdfGeneration().
  Future<EditScanSaveResult> save({
    required String scanName,
    required List<String> orderedTempPaths,
    required PdfQuality quality,
    String? folderId,
    String? folderDisplayName,
  }) async {
    final user = _supabase.currentUser;
    if (user == null) {
      throw const AuthException('Not signed in.');
    }
    if (orderedTempPaths.isEmpty) {
      throw const ValidationException('A scan must have at least one page.');
    }

    final scanId = UuidGenerator.v4();
    final relativeScanPath = _fs.buildRelativeScanPath(
      scanUuid: scanId,
      folderDisplayName: folderDisplayName,
    );
    final absScanDir = await _fs.resolveAbsolute(relativeScanPath);
    final pdfDirAbs = p.join(absScanDir, StoragePaths.pdfSubdir);

    try {
      // 1) Move staged temp images into the final folder, preserving order.
      await Directory(absScanDir).create(recursive: true);
      final pageNames = <String>[];
      for (var i = 0; i < orderedTempPaths.length; i++) {
        final src = File(orderedTempPaths[i]);
        if (!await src.exists()) continue;
        final ext = p.extension(src.path).isNotEmpty
            ? p.extension(src.path)
            : '.jpg';
        final pageName =
            'page_${(i + 1).toString().padLeft(3, '0')}$ext';
        final dest = File(p.join(absScanDir, pageName));
        // Use copy + delete instead of rename — the source may be on a
        // different volume on some Android devices.
        await src.copy(dest.path);
        try {
          await src.delete();
        } catch (_) {/* best-effort */}
        pageNames.add(pageName);
      }

      // 2) Insert Supabase row.
      final scan = await _scans.insert(
        scanId: scanId,
        scanName: scanName,
        relativeScanPath: relativeScanPath,
        folderId: folderId,
        noOfPages: pageNames.length,
        pageNamesInOrder: pageNames,
      );

      // 3) Build the payload the provider will hand to the PDF isolate.
      final pageAbsPaths =
          pageNames.map((n) => p.join(absScanDir, n)).toList();
      final payload = PdfIsolatePayload(
        imagePaths: pageAbsPaths,
        outputDirectory: pdfDirAbs,
        outputFileName: PdfNaming.generate(quality),
        compressed: quality == PdfQuality.compressed,
      );

      return EditScanSaveResult(scan: scan, pdfPayload: payload);
    } catch (e, st) {
      // Best-effort rollback of the FS — DB row is rolled back if the insert
      // failed; if it succeeded but FS later failed, the row stays referenced
      // to a (possibly partial) folder. We delete the folder defensively.
      await _fs.deleteDirectory(absScanDir);
      throw FailureMapper.map(e, st);
    }
  }
}

/// Output of [EditScanRepository.save].
class EditScanSaveResult {
  const EditScanSaveResult({required this.scan, required this.pdfPayload});
  final Scan scan;
  final PdfIsolatePayload pdfPayload;
}
