import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../library/models/scan_model.dart';
import '../../library/repository/library_repository.dart';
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
      await repo.uploadScanInBackground(zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncHelper: Failed to start upload: $e');
      if (context.mounted) {
        SnackbarUtils.showError(context, 'Failed to start upload: $e');
      }
      rethrow;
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
      await repo.downloadScanInBackground(gdBackupId, zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncHelper: Failed to start download: $e');
      if (context.mounted) {
        SnackbarUtils.showError(context, 'Failed to start download: $e');
      }
      rethrow;
    }
  }

  static List<StreamSubscription> listenToSyncEvents({
    required ScanModel scan,
    required void Function(double progress) onUploadProgress,
    required void Function(double progress) onDownloadProgress,
    required void Function(bool success, String? error) onUploadComplete,
    required void Function(bool success, String? error) onDownloadComplete,
  }) {
    final service = FlutterBackgroundService();
    final subscriptions = <StreamSubscription>[];

    // Upload Progress
    subscriptions.add(service.on('upload_progress').listen((event) {
      if (event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${scan.id}.zip') {
        onUploadProgress((event['progress'] as num).toDouble());
      }
    }));

    // Download Progress
    subscriptions.add(service.on('download_progress').listen((event) {
      if (event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${scan.id}.zip') {
        onDownloadProgress((event['progress'] as num).toDouble());
      }
    }));

    // Upload Complete
    subscriptions.add(service.on('upload_complete').listen((event) async {
      if (event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${scan.id}.zip') {
        final success = event['success'] as bool? ?? false;
        
        try {
          final scanDir = await FileUtils.scanDirPath(scan.id);
          final zipPath = '$scanDir.zip';
          await ZipService.deleteSyncedScanZipLocally(zipPath);
        } catch (e) {
          logger.logRed('SyncHelper: Failed to delete zip: $e');
        }
        
        if (success) {
          final fileId = event['fileId'] as String?;
          if (fileId != null) {
            try {
              await LibraryRepository(Supabase.instance.client)
                  .updateBackupMetadata(scan.id, fileId, DateTime.now());
            } catch (e) {
              logger.logRed('SyncHelper: Failed to update backup metadata: $e');
            }
          }
        }
        
        final error = event['error'] as String?;
        onUploadComplete(success, error);
      }
    }));

    // Download Complete
    subscriptions.add(service.on('download_complete').listen((event) async {
      if (event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${scan.id}.zip') {
        final success = event['success'] as bool? ?? false;
        
        if (success) {
          try {
            final scanDir = await FileUtils.scanDirPath(scan.id);
            final zipPath = '$scanDir.zip';
            await ZipService.extractScanImagesZip(zipPath, scanDir);
            await ZipService.deleteSyncedScanZipLocally(zipPath);

            await LibraryRepository(Supabase.instance.client)
                .updateBackupMetadata(scan.id, scan.scanGdBackupId, DateTime.now());
          } catch (e) {
            logger.logRed('SyncHelper: Failed during download complete side effects: $e');
          }
        }
        
        final error = event['error'] as String?;
        onDownloadComplete(success, error);
      }
    }));

    return subscriptions;
  }
}
