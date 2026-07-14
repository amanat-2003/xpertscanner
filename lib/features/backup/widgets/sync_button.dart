import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/bouncy_tap.dart';

enum SyncState {
  calculating,
  local,
  remote,
  uploadQueued,
  downloadQueued,
  uploading,
  downloading,
  synced,
}

class SyncButton extends StatelessWidget {
  final SyncState syncState;
  final double? progress;
  final VoidCallback? onTap;

  const SyncButton({
    super.key,
    required this.syncState,
    this.progress,
    this.onTap,
  });

  Widget _buildIcon(bool isDark) {
    if (syncState == SyncState.calculating) {
      return SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      );
    }

    if (syncState == SyncState.uploading || syncState == SyncState.downloading) {
      return SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          value: progress,
          strokeWidth: 2,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      );
    }

    final Color queueColor = isDark ? AppColors.accentBlue : AppColors.primary;

    if (syncState == SyncState.uploadQueued) {
      return Icon(
        Icons.cloud_upload,
        size: 18,
        color: queueColor,
      )
      .animate(onPlay: (controller) => controller.repeat(reverse: true))
      .fade(duration: 500.ms, begin: 0.4, end: 1.0)
      .scale(duration: 500.ms, begin: const Offset(0.85, 0.85), end: const Offset(1.15, 1.15))
      .moveY(begin: 1.5, end: -1.5, duration: 500.ms, curve: Curves.easeInOut);
    }

    if (syncState == SyncState.downloadQueued) {
      return Icon(
        Icons.cloud_download,
        size: 18,
        color: queueColor,
      )
      .animate(onPlay: (controller) => controller.repeat(reverse: true))
      .fade(duration: 500.ms, begin: 0.4, end: 1.0)
      .scale(duration: 500.ms, begin: const Offset(0.85, 0.85), end: const Offset(1.15, 1.15))
      .moveY(begin: -1.5, end: 1.5, duration: 500.ms, curve: Curves.easeInOut);
    }

    if (syncState == SyncState.synced) {
      return const Icon(
        Icons.cloud_done,
        color: Colors.green,
        size: 18,
      );
    }

    if (syncState == SyncState.remote) {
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
    final canTap = syncState == SyncState.local || syncState == SyncState.remote;
    
    return BouncyTap(
      onTap: canTap ? onTap : null,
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
