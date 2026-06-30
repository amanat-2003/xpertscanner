import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../library/models/scan_model.dart';
import '../repositories/backup_repository.dart';
import '../services/zip_service.dart';

enum SyncState {
  local,
  syncing,
  synced,
}

class SyncButton extends StatefulWidget {
  final ScanModel scan;

  const SyncButton({super.key, required this.scan});

  @override
  State<SyncButton> createState() => _SyncButtonState();
}

class _SyncButtonState extends State<SyncButton> {
  SyncState _syncState = SyncState.local;
  double _uploadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _listenToBackgroundService();
  }

  void _listenToBackgroundService() {
    final service = FlutterBackgroundService();
    
    // Listen for progress
    service.on('upload_progress').listen((event) {
      if (!mounted || event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${widget.scan.id}.zip') {
        setState(() {
          _syncState = SyncState.syncing;
          _uploadProgress = (event['progress'] as num).toDouble();
        });
      }
    });

    // Listen for completion
    service.on('upload_complete').listen((event) async {
      if (!mounted || event == null) return;
      final fileName = event['fileName'] as String?;
      if (fileName == '${widget.scan.id}.zip') {
        final success = event['success'] as bool? ?? false;
        
        final scanDir = await FileUtils.scanDirPath(widget.scan.id);
        final zipPath = '$scanDir.zip';
        await ZipService.deleteSyncedScanZipLocally(zipPath);
        
        if (!mounted) return;
        setState(() {
          _syncState = success ? SyncState.synced : SyncState.local;
          _uploadProgress = 0.0;
        });
        
        if (!success) {
          final error = event['error'] as String? ?? 'Unknown error';
          if (mounted) {
            SnackbarUtils.showError(context, 'Backup failed: $error');
          }
        }
      }
    });
  }

  Future<void> _startSync() async {
    logger.logBlue('SyncButton: _startSync tapped for scan ${widget.scan.id}');
    
    // Request notification permission to ensure the user sees the upload progress
    final hasNotificationPermission = await PermissionUtils.requestNotifications(context);
    if (!hasNotificationPermission) {
      logger.logYellow('SyncButton: Notification permission denied, upload might be killed by OS.');
      // We could return here to block the upload, but we'll proceed silently for now
      // return;
    }

    setState(() {
      _syncState = SyncState.syncing;
      _uploadProgress = 0.0;
    });

    try {
      final repo = BackupRepository();
      
      // Ensure the service is started NOW while the app is guaranteed to be in the foreground!
      await repo.ensureServiceStarted();
      
      final scanDir = await FileUtils.scanDirPath(widget.scan.id);
      final zipPath = '$scanDir.zip';
      
      logger.logBlue('SyncButton: Creating zip file at $zipPath');
      // Create ZIP file containing only the images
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

  Widget _buildIcon(bool isDark) {
    if (_syncState == SyncState.syncing) {
      return SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          value: _uploadProgress,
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

    return Icon(
      Icons.cloud_upload_outlined,
      size: 18,
      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BouncyTap(
      onTap: _syncState == SyncState.local ? _startSync : null,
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
