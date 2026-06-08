import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../utils/file_utils.dart';
import '../../features/library/models/scan_model.dart';

/// Stateless thumbnail widget — always reads from disk on every build so
/// edits (e.g. first-page deletion → new thumbnail) are reflected immediately.
///
/// Resolution order:
/// 1. `<scanDir>/thumbnail/thumb.jpg`
/// 2. `<scanDir>/<pageNamesInOrder[pageIndex]>` (first page as fallback)
/// 3. Placeholder icon
class ScanThumbnailV2 extends StatelessWidget {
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

  Future<File?> _resolve() async {
    try {
      final scanDir = await FileUtils.scanDirPath(scan.id);

      final thumb = File('$scanDir/${AppConstants.thumbnailSubDir}/thumb.jpg');
      if (thumb.existsSync()) return thumb;

      if (pageIndex < scan.pageNamesInOrder.length) {
        final page = File('$scanDir/${scan.pageNamesInOrder[pageIndex]}');
        if (page.existsSync()) return page;
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkSurfaceVar : AppColors.surfaceVariant;
    final radius = borderRadius ?? BorderRadius.circular(8);

    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: width,
        height: height,
        color: bgColor,
        child: FutureBuilder<File?>(
          future: _resolve(),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            final file = snapshot.data;
            if (file == null) {
              return Center(
                child: Icon(
                  LucideIcons.image,
                  size: 24,
                  color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                ),
              );
            }
            final cacheW = width != null
                ? (width! * MediaQuery.of(context).devicePixelRatio).round()
                : 400;
            return Image(
              image: ResizeImage.resizeIfNeeded(
                cacheW,
                null,
                _TimestampedFileImage(file, scan.updatedAt),
              ),
              fit: fit,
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
