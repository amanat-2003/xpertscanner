import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/services/file_system_service.dart';
import '../../../core/utils/timestamp_utils.dart';

/// Owns the `applicationDocumentsDirectory/temporary_scanned_images/` buffer.
///
/// flutter_doc_scanner writes processed images into the platform cache.
/// We immediately copy them here so they survive the OS clearing the cache,
/// and so Edit Scan has a stable path it can mutate.
class TempImageService {
  TempImageService._();
  static final TempImageService instance = TempImageService._();

  /// Copies each path produced by flutter_doc_scanner into the buffer
  /// directory and returns the new absolute paths in the same order.
  Future<List<String>> intake(List<String> sourcePaths) async {
    final dir = await FileSystemService.instance.tempScannedDir();
    final results = <String>[];
    final ts = TimestampUtils.fileSafe();
    for (var i = 0; i < sourcePaths.length; i++) {
      final src = File(sourcePaths[i]);
      if (!await src.exists()) continue;
      final ext = p.extension(src.path).isNotEmpty
          ? p.extension(src.path)
          : '.jpg';
      final destPath = p.join(
        dir.path,
        '${ts}_${i.toString().padLeft(3, '0')}$ext',
      );
      await src.copy(destPath);
      results.add(destPath);
    }
    return results;
  }

  /// Deletes a single page file from the temp buffer. Tolerant of misses.
  Future<void> remove(String absolutePath) async {
    final f = File(absolutePath);
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {/* best-effort */}
    }
  }
}
