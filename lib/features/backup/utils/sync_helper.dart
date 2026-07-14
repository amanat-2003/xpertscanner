import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../library/models/scan_model.dart';
import '../repositories/backup_repository.dart';
import '../services/zip_service.dart';

class SyncHelper {
  static Future<void> startUpload(BuildContext context, ScanModel scan) async {
    logger.logBlue('SyncHelper: startUpload triggered for scan ${scan.id}');
    
    final hasNotificationPermission = await PermissionUtils.requestNotifications(context);
    if (!hasNotificationPermission) {
      logger.logYellow('SyncHelper: Notification permission denied, upload might be killed by OS.');
    }

    try {
      final repo = BackupRepository();
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(scan.id);
      final zipPath = '$scanDir.zip';
      
      logger.logBlue('SyncHelper: Creating zip file at $zipPath');
      await ZipService.createScanImagesZip(scanDir, zipPath);
      
      final fileName = '${scan.id}.zip';
      logger.logBlue('SyncHelper: Triggering upload for $fileName');
      await repo.uploadScanInBackground(scan.id, zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncHelper: Failed to start upload: $e');
      if (context.mounted) {
        SnackbarUtils.showError(context, 'Failed to start upload: $e');
      }
      rethrow;
    }
  }

  static Future<void> autoStartUpload(ScanModel scan) async {
    logger.logBlue('SyncHelper: autoStartUpload triggered for scan ${scan.id}');
    
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      logger.logYellow('SyncHelper: Notification permission not granted, upload might be killed by OS.');
    }

    try {
      final repo = BackupRepository();
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(scan.id);
      final zipPath = '$scanDir.zip';
      
      logger.logBlue('SyncHelper: Creating zip file at $zipPath');
      await ZipService.createScanImagesZip(scanDir, zipPath);
      
      final fileName = '${scan.id}.zip';
      logger.logBlue('SyncHelper: Triggering upload for $fileName');
      await repo.uploadScanInBackground(scan.id, zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncHelper: Failed to start auto-upload: $e');
      // Suppress UI error for auto-upload
    }
  }

  static Future<void> startDownload(BuildContext context, ScanModel scan) async {
    logger.logBlue('SyncHelper: startDownload triggered for scan ${scan.id}');
    final gdBackupId = scan.scanGdBackupId;
    if (gdBackupId == null) {
      if (context.mounted) SnackbarUtils.showError(context, 'No backup found for this scan.');
      throw Exception('No backup found');
    }

    final hasNotificationPermission = await PermissionUtils.requestNotifications(context);
    if (!hasNotificationPermission) {
      logger.logYellow('SyncHelper: Notification permission denied, download might be killed by OS.');
    }

    try {
      final repo = BackupRepository();
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(scan.id);
      final zipPath = '$scanDir.zip';
      
      final fileName = '${scan.id}.zip';
      logger.logBlue('SyncHelper: Triggering download for $fileName');
      await repo.downloadScanInBackground(scan.id, gdBackupId, zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncHelper: Failed to start download: $e');
      if (context.mounted) {
        SnackbarUtils.showError(context, 'Failed to start download: $e');
      }
      rethrow;
    }
  }

  static Future<void> autoStartDownload(ScanModel scan) async {
    logger.logBlue('SyncHelper: autoStartDownload triggered for scan ${scan.id}');
    final gdBackupId = scan.scanGdBackupId;
    if (gdBackupId == null) {
      return;
    }

    final status = await Permission.notification.status;
    if (!status.isGranted) {
      logger.logYellow('SyncHelper: Notification permission not granted, download might be killed by OS.');
    }

    try {
      final repo = BackupRepository();
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(scan.id);
      final zipPath = '$scanDir.zip';
      
      final fileName = '${scan.id}.zip';
      logger.logBlue('SyncHelper: Triggering auto-download for $fileName');
      await repo.downloadScanInBackground(scan.id, gdBackupId, zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncHelper: Failed to start auto-download: $e');
      // Suppress UI error for auto-download
    }
  }


}
