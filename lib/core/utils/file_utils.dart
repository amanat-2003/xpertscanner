import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../constants/app_constants.dart';

/// Utility helpers for local file-system operations.
class FileUtils {
  FileUtils._();

  /// Root application documents directory (cached after first call).
  static Directory? _appDocDir;
  static Directory? _fileSystemDir;
  static Directory? _tempScannedImagesDir;
  static Directory? _remoteThumbnailsCacheDir;
  static Directory? _pickedSignaturesDir;

  static Future<Directory> get appDocDir async {
    _appDocDir ??= await getApplicationDocumentsDirectory();
    return _appDocDir!;
  }

  /// Clears the cached [appDocDir] so the next access re-resolves through
  /// `path_provider`. Tests call this in `setUp`/`tearDown` so each test
  /// picks up its own mocked temp directory.
  @visibleForTesting
  static void debugResetAppDocDir() {
    _appDocDir = null;
    _fileSystemDir = null;
    _tempScannedImagesDir = null;
    _remoteThumbnailsCacheDir = null;
    _pickedSignaturesDir = null;
  }

  /// Returns `applicationDocumentsDirectory/file_system/`.
  static Future<Directory> get fileSystemDir async {
    if (_fileSystemDir != null) return _fileSystemDir!;
    final root = await appDocDir;
    final dir = Directory('${root.path}/${AppConstants.fileSystemDir}');
    if (!await dir.exists()) await dir.create(recursive: true);
    _fileSystemDir = dir;
    return dir;
  }

  /// Absolute on-disk directory for a scan's images, pdf, and thumbnails.
  /// Layout is flat — every scan lives at `file_system/{scanId}/`, regardless
  /// of which folder (if any) it belongs to in Supabase.
  static Future<String> scanDirPath(String scanId) async {
    final fs = await fileSystemDir;
    return '${fs.path}/$scanId';
  }

  /// Returns `applicationDocumentsDirectory/temporary_scanned_images/`.
  static Future<Directory> get tempScannedImagesDir async {
    if (_tempScannedImagesDir != null) return _tempScannedImagesDir!;
    final root = await appDocDir;
    final dir = Directory('${root.path}/${AppConstants.tempScannedImagesDir}');
    if (!await dir.exists()) await dir.create(recursive: true);
    _tempScannedImagesDir = dir;
    return dir;
  }

  /// Returns `applicationDocumentsDirectory/remote_thumbnails_cache/`.
  static Future<Directory> get remoteThumbnailsCacheDir async {
    if (_remoteThumbnailsCacheDir != null) return _remoteThumbnailsCacheDir!;
    final root = await appDocDir;
    final dir = Directory('${root.path}/${AppConstants.remoteThumbnailsCacheDir}');
    if (!await dir.exists()) await dir.create(recursive: true);
    _remoteThumbnailsCacheDir = dir;
    return dir;
  }

  /// Returns `applicationDocumentsDirectory/picked_signatures/`.
  static Future<Directory> get pickedSignaturesDir async {
    if (_pickedSignaturesDir != null) return _pickedSignaturesDir!;
    final root = await appDocDir;
    final dir = Directory('${root.path}/${AppConstants.pickedSignaturesDir}');
    if (!await dir.exists()) await dir.create(recursive: true);
    _pickedSignaturesDir = dir;
    return dir;
  }

  /// Ensure a directory exists, creating it recursively if needed.
  static Future<Directory> ensureDir(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Move a file from [sourcePath] to [destPath].
  /// Creates destination directory if it doesn't exist.
  static Future<File> moveFile(String sourcePath, String destPath) async {
    final sourceFile = File(sourcePath);
    await ensureDir(File(destPath).parent.path);

    // Try rename first (same filesystem = instant). Fall back to copy+delete.
    try {
      return await sourceFile.rename(destPath);
    } on FileSystemException {
      final newFile = await sourceFile.copy(destPath);
      await sourceFile.delete();
      return newFile;
    }
  }

  /// Move all files from [sourceDir] into [destDir], preserving filenames.
  static Future<void> moveAllFiles(
    Directory sourceDir,
    Directory destDir,
  ) async {
    await ensureDir(destDir.path);
    final entities = await sourceDir.list().toList();
    for (final entity in entities) {
      if (entity is File) {
        final fileName = entity.uri.pathSegments.last;
        await moveFile(entity.path, '${destDir.path}/$fileName');
      }
    }
  }

  /// Recursively move a directory and everything inside it (files and
  /// sub-directories at any depth) from [sourcePath] to [destPath].
  ///
  /// Tries an atomic rename first (instant on the same filesystem) and falls
  /// back to a recursive copy + delete when crossing filesystems or when
  /// [destPath] already exists.
  static Future<void> moveDirectoryRecursively(
    String sourcePath,
    String destPath,
  ) async {
    final sourceDir = Directory(sourcePath);
    if (!await sourceDir.exists()) return;

    // Fast path: atomic rename when destination doesn't yet exist.
    if (!await Directory(destPath).exists()) {
      try {
        await ensureDir(Directory(destPath).parent.path);
        await sourceDir.rename(destPath);
        return;
      } on FileSystemException {
        // Cross-filesystem move — fall through to recursive copy.
      }
    }

    // Slow path: merge contents into destination, then delete source.
    await ensureDir(destPath);
    for (final entity in await sourceDir.list().toList()) {
      final name = entity.path
          .split(RegExp(r'[\\/]'))
          .lastWhere((s) => s.isNotEmpty, orElse: () => '');
      if (entity is File) {
        await moveFile(entity.path, '$destPath/$name');
      } else if (entity is Directory) {
        await moveDirectoryRecursively(entity.path, '$destPath/$name');
      }
    }
    await sourceDir.delete(recursive: true);
  }

  /// Delete a directory and everything inside it.
  static Future<void> deleteDirectory(String path) async {
    final dir = Directory(path);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// Delete all contents of [tempScannedImagesDir] (clears staging area).
  static Future<void> clearTempScannedImages() async {
    final dir = await tempScannedImagesDir;
    if (await dir.exists()) {
      await dir.delete(recursive: true);
      await dir.create(); // re-create empty directory
    }
  }

  /// Delete the entire pdf sub-directory for a scan, removing all cached PDFs.
  static Future<void> clearPdfDirectory(String scanId) async {
    final dirPath = await scanDirPath(scanId);
    final pdfDir = Directory('$dirPath/${AppConstants.pdfSubDir}');
    if (await pdfDir.exists()) {
      await pdfDir.delete(recursive: true);
    }
  }

  /// List image files (jpeg) inside a directory, sorted by name.
  static Future<List<File>> listImages(String directoryPath) async {
    final dir = Directory(directoryPath);
    if (!await dir.exists()) return [];
    final entities = await dir.list(followLinks: false).toList();
    final files =
        entities
            .whereType<File>()
            .where(
              (f) =>
                  f.path.endsWith('.jpeg') ||
                  f.path.endsWith('.jpg') ||
                  f.path.endsWith('.png'),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  /// List immediate sub-directories inside a directory.
  static Future<List<Directory>> listSubDirs(String directoryPath) async {
    final dir = Directory(directoryPath);
    if (!await dir.exists()) return [];
    final entities = await dir.list(followLinks: false).toList();
    return entities.whereType<Directory>().toList();
  }
}
