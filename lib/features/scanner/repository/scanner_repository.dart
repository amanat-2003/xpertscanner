import 'dart:io';
import 'package:flutter_doc_scanner/flutter_doc_scanner.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';

/// Wraps flutter_doc_scanner and manages moving scanned images
/// from the OS temp directory to our staging area.
class ScannerRepository {
  /// Launch the native document scanner and return processed image paths
  /// already moved to applicationDocumentsDirectory/temporary_scanned_images/.
  Future<List<String>> scanDocuments() async {
    // Launch the scanner — returns ImageScanResult with image file paths.
    final result = await FlutterDocScanner().getScannedDocumentAsImages(
      page: AppConstants.maxScanPages,
      imageFormat: ImageFormat.jpeg,
      quality: AppConstants.scanImageQuality,
    );

    if (result == null) return [];

    final List<String> tempPaths = result.images;

    if (tempPaths.isEmpty) return [];

    // Move all images to our staging directory.
    final stagingDir = await FileUtils.tempScannedImagesDir;
    final movedPaths = <String>[];

    for (int i = 0; i < tempPaths.length; i++) {
      String rawPath = tempPaths[i];
      if (rawPath.startsWith('file://')) {
        rawPath = Uri.parse(rawPath).toFilePath();
      }
      final source = File(rawPath);
      if (!source.existsSync()) continue;

      // Preserve order via zero-padded index naming.
      final ext = source.path.split('.').last;
      final destName = 'scan_${i.toString().padLeft(3, '0')}.$ext';
      final destPath = '${stagingDir.path}/$destName';

      final moved = await FileUtils.moveFile(source.path, destPath);
      movedPaths.add(moved.path);
    }

    return movedPaths;
  }

  /// Scan additional pages and append them to the staging area.
  /// [existingCount] is used to continue the naming sequence.
  Future<List<String>> scanAdditionalPages(int existingCount) async {
    final result = await FlutterDocScanner().getScannedDocumentAsImages(
      page: AppConstants.maxScanPages,
      imageFormat: ImageFormat.jpeg,
      quality: AppConstants.scanImageQuality,
    );

    if (result == null) return [];

    final List<String> tempPaths = result.images;

    if (tempPaths.isEmpty) return [];

    final stagingDir = await FileUtils.tempScannedImagesDir;
    final movedPaths = <String>[];

    for (int i = 0; i < tempPaths.length; i++) {
      String rawPath = tempPaths[i];
      if (rawPath.startsWith('file://')) {
        rawPath = Uri.parse(rawPath).toFilePath();
      }
      final source = File(rawPath);
      if (!source.existsSync()) continue;

      final ext = source.path.split('.').last;
      final index = existingCount + i;
      final destName = 'scan_${index.toString().padLeft(3, '0')}.$ext';
      final destPath = '${stagingDir.path}/$destName';

      final moved = await FileUtils.moveFile(source.path, destPath);
      movedPaths.add(moved.path);
    }

    return movedPaths;
  }
}
