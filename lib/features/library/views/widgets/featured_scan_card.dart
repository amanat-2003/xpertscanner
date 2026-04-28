import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/services/file_system_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/timestamp_utils.dart';
import '../../data/scan_model.dart';

/// Hero card for the most recent scan with the four primary actions.
class FeaturedScanCard extends StatelessWidget {
  const FeaturedScanCard({
    super.key,
    required this.scan,
    required this.onSharePdf,
    required this.onSaveToGallery,
    required this.onDelete,
    required this.onMore,
    required this.onTap,
  });

  final Scan scan;
  final VoidCallback onSharePdf;
  final VoidCallback onSaveToGallery;
  final VoidCallback onDelete;
  final VoidCallback onMore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: _FeaturedThumbnail(scan: scan),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scan.scanName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${scan.noOfPages} page${scan.noOfPages == 1 ? '' : 's'} · ${TimestampUtils.displayDate(scan.scanLastUpdateTime)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      _ActionChip(
                        icon: Icons.ios_share,
                        label: AppStrings.sharePdf,
                        onTap: onSharePdf,
                      ),
                      _ActionChip(
                        icon: Icons.image_outlined,
                        label: AppStrings.saveImagesToGallery,
                        onTap: onSaveToGallery,
                      ),
                      _ActionChip(
                        icon: Icons.delete_outline,
                        label: AppStrings.delete,
                        destructive: true,
                        onTap: onDelete,
                      ),
                      _ActionChip(
                        icon: Icons.more_horiz,
                        label: AppStrings.more,
                        onTap: onMore,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fg = destructive ? colors.error : colors.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _FeaturedThumbnail extends StatefulWidget {
  const _FeaturedThumbnail({required this.scan});
  final Scan scan;

  @override
  State<_FeaturedThumbnail> createState() => _FeaturedThumbnailState();
}

class _FeaturedThumbnailState extends State<_FeaturedThumbnail> {
  Future<File?>? _future;

  @override
  void initState() {
    super.initState();
    _future = _resolve();
  }

  Future<File?> _resolve() async {
    final names = widget.scan.pageNamesInOrder;
    if (names.isEmpty) return null;
    final fs = context.read<FileSystemService>();
    final dir = await fs.resolveAbsolute(widget.scan.scanPath);
    final f = File(p.join(dir, names.first));
    return await f.exists() ? f : null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<File?>(
      future: _future,
      builder: (_, snap) {
        final file = snap.data;
        if (file == null) {
          return Container(
            color: colors.surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(Icons.description_outlined,
                size: 48, color: colors.onSurfaceVariant),
          );
        }
        return Image.file(file, fit: BoxFit.cover);
      },
    );
  }
}
