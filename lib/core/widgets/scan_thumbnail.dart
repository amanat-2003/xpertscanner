import 'dart:io';
import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../utils/file_utils.dart';

/// Renders the cached page-preview(s) for a scan.
///
/// Reads from `<scanPath>/thumbnails/thumb_00N.jpg` (generated alongside
/// the PDF via [ThumbnailGenerator]). Falls back to the full-size first
/// page on disk if a thumbnail is missing (legacy scans saved before
/// thumbnails existed), then to a placeholder icon.
///
/// * [stacked] = false (default): single first-page thumbnail. Used by
///   Finder tiles and non-featured Library cards.
/// * [stacked] = true: 3-page peek-stack. Used by the Library featured card.
class ScanThumbnail extends StatefulWidget {
  /// Relative scan path, e.g. `file_system/<folder>/<uuid>` — the same
  /// value stored in `scans.scan_path` in Supabase.
  final String scanPath;

  /// Page filenames in display order (used for fallback to full-size
  /// images when thumbnails aren't available).
  final List<String> pageNamesInOrder;

  final bool stacked;
  final BorderRadius borderRadius;
  final BoxFit fit;

  const ScanThumbnail({
    super.key,
    required this.scanPath,
    required this.pageNamesInOrder,
    this.stacked = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.fit = BoxFit.cover,
  });

  @override
  State<ScanThumbnail> createState() => _ScanThumbnailState();
}

class _ScanThumbnailState extends State<ScanThumbnail> {
  /// Resolved absolute paths (in priority order: cached thumb → full image).
  List<String>? _resolved;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant ScanThumbnail old) {
    super.didUpdateWidget(old);
    if (old.scanPath != widget.scanPath ||
        old.pageNamesInOrder.length != widget.pageNamesInOrder.length ||
        old.stacked != widget.stacked) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final base = (await FileUtils.appDocDir).path;
    final scanDir = '$base/${widget.scanPath}';
    final thumbDir = '$scanDir/${AppConstants.thumbnailsSubDir}';

    final wantCount = widget.stacked ? AppConstants.thumbnailMaxCount : 1;
    final out = <String>[];

    for (int i = 0; i < wantCount; i++) {
      final padded = i.toString().padLeft(3, '0');
      final thumb = '$thumbDir/thumb_$padded.jpg';
      if (File(thumb).existsSync()) {
        out.add(thumb);
        continue;
      }
      // Legacy scans (pre-thumbnail support) — fall back to full image.
      if (i < widget.pageNamesInOrder.length) {
        final full = '$scanDir/${widget.pageNamesInOrder[i]}';
        if (File(full).existsSync()) out.add(full);
      }
    }

    if (mounted) setState(() => _resolved = out);
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved == null) {
      return ClipRRect(
        borderRadius: widget.borderRadius,
        child: Container(color: AppColors.surfaceVariant),
      );
    }

    if (_resolved!.isEmpty) return _placeholder();

    if (!widget.stacked || _resolved!.length == 1) {
      return ClipRRect(
        borderRadius: widget.borderRadius,
        child: Image.file(
          File(_resolved!.first),
          fit: widget.fit,
          cacheWidth: 480,
          errorBuilder: (_, __, ___) => _placeholder(),
        ),
      );
    }

    // Stacked layout: render each thumbnail as an Expanded segment.
    return Row(
      children: List.generate(_resolved!.length, (i) {
        final isLast = i == _resolved!.length - 1;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: isLast ? 0 : 6),
            child: ClipRRect(
              borderRadius: widget.borderRadius,
              child: Image.file(
                File(_resolved![i]),
                fit: widget.fit,
                cacheWidth: 360,
                errorBuilder: (_, __, ___) => _placeholder(),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _placeholder() {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Container(
        color: AppColors.surfaceVariant,
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_outlined,
          size: 24,
          color: AppColors.textHint,
        ),
      ),
    );
  }
}
