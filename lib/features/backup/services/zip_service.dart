import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import '../../../core/logger/app_logger.dart';

class ZipServiceArgs {
  final String sourceDir;
  final String targetZipPath;

  ZipServiceArgs(this.sourceDir, this.targetZipPath);
}

class ZipService {
  /// Creates a ZIP file containing only the files (no subdirectories) inside [sourceDir].
  /// Runs on a background isolate to avoid blocking the UI thread.
  static Future<void> createScanImagesZip(String sourceDir, String targetZipPath) async {
    logger.logBlue('ZipService: Spawning isolate to zip $sourceDir into $targetZipPath');
    await compute(_createZipIsolate, ZipServiceArgs(sourceDir, targetZipPath));
    logger.logGreen('ZipService: Successfully created zip at $targetZipPath');
  }

  static void _createZipIsolate(ZipServiceArgs args) {
    final archive = Archive();

    final dir = Directory(args.sourceDir);
    if (dir.existsSync()) {
      final entities = dir.listSync(recursive: false);
      for (final entity in entities) {
        if (entity is File) {
          final isImage = entity.path.endsWith('.jpeg') || 
                          entity.path.endsWith('.jpg') || 
                          entity.path.endsWith('.png');
          if (isImage) {
            final fileName = entity.uri.pathSegments.last;
            final bytes = entity.readAsBytesSync();
            archive.addFile(ArchiveFile(fileName, bytes.length, bytes));
          }
        }
      }
    }
    
    final zipData = ZipEncoder().encode(archive);
    if (zipData != null) {
      File(args.targetZipPath).writeAsBytesSync(zipData);
    }
  }

  /// Deletes the local ZIP file after it has been synced.
  static Future<void> deleteSyncedScanZipLocally(String targetZipPath) async {
    logger.logBlue('ZipService: Deleting local zip at $targetZipPath');
    final file = File(targetZipPath);
    if (await file.exists()) {
      await file.delete();
      logger.logGreen('ZipService: Successfully deleted local zip');
    } else {
      logger.logYellow('ZipService: Zip file not found at $targetZipPath for deletion');
    }
  }
}
