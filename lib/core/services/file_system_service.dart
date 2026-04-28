import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/storage_paths.dart';

/// Resolves the platform-specific applicationDocumentsDirectory and exposes
/// helpers for the canonical XpertScanner directory layout.
///
/// All persisted paths in Supabase are stored RELATIVE to the docs dir
/// (per plan D2), so this service is responsible for converting between
/// "scan_path" rows and absolute paths at runtime.
class FileSystemService {
  FileSystemService._();
  static final FileSystemService instance = FileSystemService._();

  Directory? _docsDir;

  /// Cached lookup so repeated joins don't re-hit platform channels.
  Future<Directory> get docsDir async =>
      _docsDir ??= await getApplicationDocumentsDirectory();

  /// Absolute path to `applicationDocumentsDirectory/file_system/`.
  Future<Directory> fileSystemRoot() async {
    final root = Directory(p.join((await docsDir).path, StoragePaths.fileSystemRoot));
    if (!await root.exists()) await root.create(recursive: true);
    return root;
  }

  /// Absolute path to the temporary scanned-images buffer.
  Future<Directory> tempScannedDir() async {
    final dir = Directory(p.join((await docsDir).path, StoragePaths.tempScanned));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Convert a relative scan_path (`file_system/Work/{uuid}`) → absolute path.
  Future<String> resolveAbsolute(String relative) async {
    return p.join((await docsDir).path, relative);
  }

  /// Convert absolute path → relative-to-docsDir path. Throws if not under it.
  Future<String> toRelative(String absolutePath) async {
    final base = (await docsDir).path;
    if (!p.isWithin(base, absolutePath) && p.normalize(absolutePath) != p.normalize(base)) {
      throw ArgumentError('Path is not inside applicationDocumentsDirectory');
    }
    return p.relative(absolutePath, from: base);
  }

  /// Build the canonical relative scan_path for a new scan.
  ///   With folder:    file_system/{folder_display_name}/{scan_uuid}
  ///   At root:        file_system/{scan_uuid}
  String buildRelativeScanPath({
    required String scanUuid,
    String? folderDisplayName,
  }) {
    final segments = <String>[StoragePaths.fileSystemRoot];
    if (folderDisplayName != null && folderDisplayName.isNotEmpty) {
      segments.add(folderDisplayName);
    }
    segments.add(scanUuid);
    return p.joinAll(segments);
  }

  /// Wipes the temp_scanned directory; tolerant of missing dir.
  Future<void> clearTempScanned() async {
    final dir = await tempScannedDir();
    if (await dir.exists()) {
      await for (final entry in dir.list()) {
        try {
          await entry.delete(recursive: true);
        } catch (_) {/* best-effort cleanup */}
      }
    }
  }

  /// Recursively delete a directory if it exists.
  Future<void> deleteDirectory(String absolutePath) async {
    final dir = Directory(absolutePath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}
