import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../utils/file_utils.dart';
import '../widgets/shimmer_box.dart';
import '../../features/backup/services/thumbnail_download_service.dart';
import '../../features/library/models/scan_model.dart';

/// Stateful thumbnail widget — caches the resolution Future and only re-reads
/// from disk when the scan's updatedAt, scanContentUpdatedAt, or pageIndex changes.
///
/// Resolution order:
/// 1. `<scanDir>/thumbnail/thumb.jpg`
/// 2. `<scanDir>/<pageNamesInOrder[pageIndex]>` (first page as fallback)
/// 3. Placeholder icon
class ScanThumbnailV2 extends StatefulWidget {
  final ScanModel scan;
  final int pageIndex;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const ScanThumbnailV2({
    super.key,
    required this.scan,
    this.pageIndex = 0,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  State<ScanThumbnailV2> createState() => _ScanThumbnailV2State();
}

class _ScanThumbnailV2State extends State<ScanThumbnailV2> {
  late Future<File?> _resolveFuture;

  @override
  void initState() {
    super.initState();
    _resolveFuture = _resolve();
  }

  @override
  void didUpdateWidget(ScanThumbnailV2 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scan.id != oldWidget.scan.id) {
      ThumbnailDownloadService.instance.removeInterest(oldWidget.scan.id);
    }
    if (widget.scan.updatedAt != oldWidget.scan.updatedAt ||
        widget.scan.scanContentUpdatedAt != oldWidget.scan.scanContentUpdatedAt ||
        widget.pageIndex != oldWidget.pageIndex) {
      setState(() {
        _resolveFuture = _resolve();
      });
    }
  }

  @override
  void dispose() {
    ThumbnailDownloadService.instance.removeInterest(widget.scan.id);
    super.dispose();
  }

  Future<File?> _resolve() async {
    try {
      final scanDir = await FileUtils.scanDirPath(widget.scan.id);

      // 1. Local active scan
      final thumb = File('$scanDir/${AppConstants.thumbnailSubDir}/thumb.jpg');
      if (await thumb.exists()) return thumb;

      // 2. Remote thumbnail cache
      final cacheDir = await FileUtils.remoteThumbnailsCacheDir;
      final cachedThumb = File('${cacheDir.path}/${widget.scan.id}.jpg');
      if (await cachedThumb.exists()) {
        return cachedThumb;
      }

      // Download from GD if not in cache
      if (widget.scan.thumbnailGdBackupId != null) {
        try {
          final downloadedThumb = await ThumbnailDownloadService.instance.getThumbnail(
            scanId: widget.scan.id,
            gdBackupId: widget.scan.thumbnailGdBackupId!,
            cachedThumbPath: cachedThumb.path,
          );
          if (downloadedThumb != null && await downloadedThumb.exists()) {
            return downloadedThumb;
          }
        } catch (_) {}
      }

      // 3. Actual image files from scan
      if (widget.pageIndex < widget.scan.pageNamesInOrder.length) {
        final page = File('$scanDir/${widget.scan.pageNamesInOrder[widget.pageIndex]}');
        if (await page.exists()) return page;
      }
    } catch (_) {}
    // 4. Placeholder
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkSurfaceVar : AppColors.surfaceVariant;
    final radius = widget.borderRadius ?? BorderRadius.circular(8);

    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: widget.width,
        height: widget.height,
        color: bgColor,
        child: FutureBuilder<File?>(
          future: _resolveFuture,
          builder: (context, snapshot) {
            Widget content;
            if (snapshot.connectionState != ConnectionState.done) {
              content = ShimmerBox(
                key: ValueKey('shimmer_${widget.scan.id}_${widget.scan.updatedAt.millisecondsSinceEpoch}_${widget.pageIndex}'),
                width: widget.width ?? double.infinity,
                height: widget.height ?? double.infinity,
                borderRadius: BorderRadius.zero,
              );
            } else {
              final file = snapshot.data;
              if (file == null) {
                content = Center(
                  key: ValueKey('placeholder_${widget.scan.id}_${widget.scan.updatedAt.millisecondsSinceEpoch}_${widget.pageIndex}'),
                  child: Icon(
                    LucideIcons.image,
                    size: 24,
                    color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                  ),
                );
              } else {
                final cacheW = widget.width != null
                    ? (widget.width! * MediaQuery.devicePixelRatioOf(context))
                        .round()
                        .clamp(
                          AppConstants.minThumbnailCacheWidth,
                          AppConstants.maxThumbnailCacheWidth,
                        )
                    : AppConstants.defaultThumbnailCacheWidth;
                content = SizedBox(
                  key: ValueKey('${file.path}_${widget.scan.updatedAt.millisecondsSinceEpoch}'),
                  width: double.infinity,
                  height: double.infinity,
                  child: Image(
                    image: ResizeImage.resizeIfNeeded(
                      cacheW,
                      null,
                      _TimestampedFileImage(file, widget.scan.updatedAt),
                    ),
                    fit: widget.fit,
                  ),
                );
              }
            }

            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: content,
            );
          },
        ),
      ),
    );
  }
}

/// [FileImage] subclass that folds [timestamp] into its cache key.
/// When the file is overwritten at the same path (e.g. after a scan edit),
/// a changed timestamp produces a new cache key, forcing Flutter's
/// ImageCache to re-read from disk instead of returning stale bytes.
class _TimestampedFileImage extends FileImage {
  final DateTime timestamp;

  const _TimestampedFileImage(super.file, this.timestamp);

  @override
  bool operator ==(Object other) =>
      other is _TimestampedFileImage &&
      file.path == other.file.path &&
      timestamp == other.timestamp;

  @override
  int get hashCode => Object.hash(file.path, timestamp);
}
