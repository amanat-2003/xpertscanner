import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import 'package:provider/provider.dart';
import '../../library/models/scan_model.dart';
import '../../library/repository/library_repository.dart';
import '../../library/providers/library_provider.dart';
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

  static List<StreamSubscription> listenToSyncEvents({
    required ScanModel scan,
    required BuildContext context,
    required void Function(bool isQueued) onUploadQueued,
    required void Function(bool isQueued) onDownloadQueued,
    required void Function(double progress) onUploadProgress,
    required void Function(double progress) onDownloadProgress,
    required void Function(bool success, String? error) onUploadComplete,
    required void Function(bool success, String? error) onDownloadComplete,
  }) {
    final service = FlutterBackgroundService();
    final subscriptions = <StreamSubscription>[];

    // Queue Updated
    subscriptions.add(service.on('queue_updated').listen((event) {
      if (event == null) return;
      final queuedIds = List<String>.from(event['queuedIds'] ?? []);
      final actions = List<String>.from(event['actions'] ?? []);
      
      final index = queuedIds.indexOf(scan.id);
      if (index != -1) {
        final action = actions[index];
        if (action == 'upload') {
          onUploadQueued(true);
        } else if (action == 'download') {
          onDownloadQueued(true);
        }
      } else {
        onUploadQueued(false);
        onDownloadQueued(false);
      }
    }));

    // Duplicate Rejected
    subscriptions.add(service.on('duplicate_task_rejected').listen((event) {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId == scan.id) {
        if (context.mounted) {
          SnackbarUtils.showInfo(context, 'Scan is already in the queue. Please wait.');
        }
      }
    }));

    // Upload Progress
    subscriptions.add(service.on('upload_progress').listen((event) {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId == scan.id) {
        onUploadProgress((event['progress'] as num).toDouble());
      }
    }));

    // Download Progress
    subscriptions.add(service.on('download_progress').listen((event) {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId == scan.id) {
        onDownloadProgress((event['progress'] as num).toDouble());
      }
    }));

    // Upload Complete
    subscriptions.add(service.on('upload_complete').listen((event) async {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId == scan.id) {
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
              final now = DateTime.now().toUtc();
              await LibraryRepository(Supabase.instance.client)
                  .updateBackupMetadata(scan.id, fileId, now);
                  
              if (context.mounted) {
                final newScan = scan.copyWith(
                  scanGdBackupId: fileId,
                  lastBackedUpAt: now,
                );
                context.read<LibraryProvider>().syncScanInMemory(newScan);
              }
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
      final scanId = event['scanId'] as String?;
      if (scanId == scan.id) {
        final success = event['success'] as bool? ?? false;
        
        if (success) {
          try {
            final scanDir = await FileUtils.scanDirPath(scan.id);
            final zipPath = '$scanDir.zip';
            await ZipService.extractScanImagesZip(zipPath, scanDir);
            await ZipService.deleteSyncedScanZipLocally(zipPath);

            final now = DateTime.now().toUtc();
            await LibraryRepository(Supabase.instance.client)
                .updateBackupMetadata(scan.id, scan.scanGdBackupId, now);
                
            if (context.mounted) {
              final newScan = scan.copyWith(
                lastBackedUpAt: now,
                scanContentUpdatedAt: now,
              );
              context.read<LibraryProvider>().syncScanInMemory(newScan);
            }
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
