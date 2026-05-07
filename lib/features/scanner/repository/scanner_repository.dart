import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_doc_scanner/flutter_doc_scanner.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';

/// Wraps flutter_doc_scanner and manages moving scanned images
/// from the OS temp directory to our staging area.
class ScannerRepository {
  Future<bool> _isEmulator() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      return !androidInfo.isPhysicalDevice;
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      return !iosInfo.isPhysicalDevice;
    }
    return false;
  }

  /// Launch the native document scanner and return processed image paths
  /// already moved to applicationDocumentsDirectory/temporary_scanned_images/.
  Future<List<String>> scanDocuments() async {
    List<String> tempPaths = [];

    if (await _isEmulator()) {
      // Mock for emulators using gallery picker
      final ImagePicker picker = ImagePicker();
      final List<XFile> images = await picker.pickMultiImage(
        limit: AppConstants.maxScanPages,
        imageQuality: (AppConstants.scanImageQuality * 100).toInt(),
      );
      if (images.isEmpty) return [];
      tempPaths = images.map((e) => e.path).toList();
    } else {
      try {
        final result = await FlutterDocScanner().getScannedDocumentAsImages(
          page: AppConstants.maxScanPages,
          imageFormat: ImageFormat.jpeg,
          quality: AppConstants.scanImageQuality,
        );
        if (result == null) return [];
        tempPaths = result.images;
      } on PlatformException catch (e) {
        throw Exception(
          'Scanner error: ${e.message}\nMake sure Play Services is updated.',
        );
      } catch (e) {
        throw Exception('Failed to start scanner: $e');
      }
    }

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
    List<String> tempPaths = [];

    if (await _isEmulator()) {
      // Mock for emulators
      final ImagePicker picker = ImagePicker();
      final List<XFile> images = await picker.pickMultiImage(
        limit: AppConstants.maxScanPages,
        imageQuality: (AppConstants.scanImageQuality * 100).toInt(),
      );
      if (images.isEmpty) return [];
      tempPaths = images.map((e) => e.path).toList();
    } else {
      try {
        final result = await FlutterDocScanner().getScannedDocumentAsImages(
          page: AppConstants.maxScanPages,
          imageFormat: ImageFormat.jpeg,
          quality: AppConstants.scanImageQuality,
        );
        if (result == null) return [];
        tempPaths = result.images;
      } on PlatformException catch (e) {
        throw Exception(
          'Scanner error: ${e.message}\nMake sure Play Services is updated.',
        );
      } catch (e) {
        throw Exception('Failed to start scanner: $e');
      }
    }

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
