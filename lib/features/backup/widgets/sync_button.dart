import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../library/models/scan_model.dart';
import '../../library/repository/library_repository.dart';
import '../repositories/backup_repository.dart';
import '../services/zip_service.dart';

enum SyncState {
  local,
  remote,
  uploading,
  downloading,
  synced,
}

class SyncButton extends StatefulWidget {
  final ScanModel scan;
  final SyncState initialSyncState;

  const SyncButton({super.key, required this.scan, required this.initialSyncState});

  @override
  State<SyncButton> createState() => SyncButtonState();
}

class SyncButtonState extends State<SyncButton> {
  late SyncState _syncState;
  double _progress = 0.0;

  SyncState get syncState => _syncState;

  @override
  void initState() {
    super.initState();
    _syncState = widget.initialSyncState;
    _listenToBackgroundService();
  }

  @override
  void didUpdateWidget(SyncButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSyncState != oldWidget.initialSyncState) {
      if (_syncState != SyncState.uploading && _syncState != SyncState.downloading) {
        _syncState = widget.initialSyncState;
      }
    }
  }

  void _listenToBackgroundService() {
    final service = FlutterBackgroundService();
    
    // Listen for upload progress
    service.on('upload_progress').listen((event) {
      if (!mounted || event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${widget.scan.id}.zip') {
        setState(() {
          _syncState = SyncState.uploading;
          _progress = (event['progress'] as num).toDouble();
        });
      }
    });

    // Listen for download progress
    service.on('download_progress').listen((event) {
      if (!mounted || event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${widget.scan.id}.zip') {
        setState(() {
          _syncState = SyncState.downloading;
          _progress = (event['progress'] as num).toDouble();
        });
      }
    });

    // Listen for upload completion
    service.on('upload_complete').listen((event) async {
      if (!mounted || event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${widget.scan.id}.zip') {
        final success = event['success'] as bool? ?? false;
        
        final scanDir = await FileUtils.scanDirPath(widget.scan.id);
        final zipPath = '$scanDir.zip';
        await ZipService.deleteSyncedScanZipLocally(zipPath);
        
        if (success) {
          final fileId = event['fileId'] as String?;
          if (fileId != null) {
            await LibraryRepository(Supabase.instance.client)
                .updateBackupMetadata(widget.scan.id, fileId, DateTime.now());
          }
        }
        
        if (!mounted) return;
        setState(() {
          _syncState = success ? SyncState.synced : SyncState.local;
          _progress = 0.0;
        });
        
        if (!success) {
          final error = event['error'] as String? ?? 'Unknown error';
          if (mounted) SnackbarUtils.showError(context, 'Backup failed: $error');
        }
      }
    });

    // Listen for download completion
    service.on('download_complete').listen((event) async {
      if (!mounted || event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${widget.scan.id}.zip') {
        final success = event['success'] as bool? ?? false;
        
        if (success) {
          final scanDir = await FileUtils.scanDirPath(widget.scan.id);
          final zipPath = '$scanDir.zip';
          await ZipService.extractScanImagesZip(zipPath, scanDir);
          await ZipService.deleteSyncedScanZipLocally(zipPath);

          await LibraryRepository(Supabase.instance.client)
              .updateBackupMetadata(widget.scan.id, widget.scan.scanGdBackupId, DateTime.now());
        }
        
        if (!mounted) return;
        setState(() {
          _syncState = success ? SyncState.synced : SyncState.remote;
          _progress = 0.0;
        });
        
        if (!success) {
          final error = event['error'] as String? ?? 'Unknown error';
          if (mounted) SnackbarUtils.showError(context, 'Download failed: $error');
        }
      }
    });
  }

  Future<void> startSync() async {
    if (_syncState == SyncState.remote) {
      await startDownload();
      return;
    }

    logger.logBlue('SyncButton: startSync tapped for scan ${widget.scan.id}');
    
    final hasNotificationPermission = await PermissionUtils.requestNotifications(context);
    if (!hasNotificationPermission) {
      logger.logYellow('SyncButton: Notification permission denied, upload might be killed by OS.');
    }

    setState(() {
      _syncState = SyncState.uploading;
      _progress = 0.0;
    });

    try {
      final repo = BackupRepository();
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(widget.scan.id);
      final zipPath = '$scanDir.zip';
      
      logger.logBlue('SyncButton: Creating zip file at $zipPath');
      await ZipService.createScanImagesZip(scanDir, zipPath);
      
      final fileName = '${widget.scan.id}.zip';
      logger.logBlue('SyncButton: Triggering upload for $fileName');
      await repo.uploadScanInBackground(zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncButton: Failed to start upload: $e');
      if (mounted) {
        setState(() {
          _syncState = SyncState.local;
        });
        SnackbarUtils.showError(context, 'Failed to start upload: $e');
      }
    }
  }

  Future<void> startDownload() async {
    logger.logBlue('SyncButton: startDownload tapped for scan ${widget.scan.id}');
    final gdBackupId = widget.scan.scanGdBackupId;
    if (gdBackupId == null) {
      SnackbarUtils.showError(context, 'No backup found for this scan.');
      return;
    }

    final hasNotificationPermission = await PermissionUtils.requestNotifications(context);
    if (!hasNotificationPermission) {
      logger.logYellow('SyncButton: Notification permission denied, download might be killed by OS.');
    }

    setState(() {
      _syncState = SyncState.downloading;
      _progress = 0.0;
    });

    try {
      final repo = BackupRepository();
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(widget.scan.id);
      final zipPath = '$scanDir.zip';
      
      final fileName = '${widget.scan.id}.zip';
      logger.logBlue('SyncButton: Triggering download for $fileName');
      await repo.downloadScanInBackground(gdBackupId, zipPath, fileName);
    } catch (e) {
      logger.logRed('SyncButton: Failed to start download: $e');
      if (mounted) {
        setState(() {
          _syncState = SyncState.remote;
        });
        SnackbarUtils.showError(context, 'Failed to start download: $e');
      }
    }
  }

  Widget _buildIcon(bool isDark) {
    if (_syncState == SyncState.uploading || _syncState == SyncState.downloading) {
      return SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          value: _progress,
          strokeWidth: 2,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      );
    }

    if (_syncState == SyncState.synced) {
      return const Icon(
        Icons.cloud_done,
        color: Colors.green,
        size: 18,
      );
    }

    if (_syncState == SyncState.remote) {
      return Icon(
        Icons.cloud_download_outlined,
        size: 18,
        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
      );
    }

    return Icon(
      Icons.cloud_upload_outlined,
      size: 18,
      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canTap = _syncState == SyncState.local || _syncState == SyncState.remote;
    return BouncyTap(
      onTap: canTap ? startSync : null,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: (isDark ? AppColors.darkSurfaceVar : AppColors.surfaceVariant)
              .withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: _buildIcon(isDark),
        ),
      ),
    );
  }
}
