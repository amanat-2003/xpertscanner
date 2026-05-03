import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';

import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../utils/file_utils.dart';
import '../../features/library/models/scan_model.dart';

/// Reusable thumbnail widget for a scan page, backed by the pre-generated
/// JPGs at `<scanDir>/thumbnail/thumb_NNN.jpg`. Falls back to the full-size
/// page image (or a placeholder icon) when the thumbnail file is missing
/// — important for scans saved before the thumbnail pipeline was introduced.
class ScanThumbnail extends StatefulWidget {
  final ScanModel scan;
  final int pageIndex;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const ScanThumbnail({
    super.key,
    required this.scan,
    this.pageIndex = 0,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  State<ScanThumbnail> createState() => _ScanThumbnailState();
}

class _ScanThumbnailState extends State<ScanThumbnail> {
  Future<File?>? _resolution;

  @override
  void initState() {
    super.initState();
    _resolution = _resolve();
  }

  @override
  void didUpdateWidget(covariant ScanThumbnail old) {
    super.didUpdateWidget(old);
    // Re-resolve if the scan id, page index, or pdf changed (e.g. after edit).
    if (old.scan.id != widget.scan.id ||
        old.scan.updatedAt != widget.scan.updatedAt ||
        old.pageIndex != widget.pageIndex) {
      _resolution = _resolve();
    }
  }

  Future<File?> _resolve() async {
    final base = (await FileUtils.appDocDir).path;
    final scanDir = '$base/${widget.scan.scanPath}';
    final indexStr = widget.pageIndex.toString().padLeft(3, '0');

    // Preferred: pre-generated thumbnail.
    final thumb = File(
      '$scanDir/${AppConstants.thumbnailSubDir}/thumb_$indexStr.jpg',
    );
    if (thumb.existsSync()) return thumb;

    // Fallback: original page image.
    if (widget.pageIndex < widget.scan.pageNamesInOrder.length) {
      final original = File(
        '$scanDir/${widget.scan.pageNamesInOrder[widget.pageIndex]}',
      );
      if (original.existsSync()) return original;
    }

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
          future: _resolution,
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
                  color: isDark
                      ? AppColors.darkTextHint
                      : AppColors.textHint,
                ),
              );
            }
            return Image.file(
              file,
              fit: widget.fit,
              cacheWidth: widget.width != null
                  ? (widget.width! * MediaQuery.of(context).devicePixelRatio)
                        .round()
                  : 400,
            );
          },
        ),
      ),
    );
  }
}
