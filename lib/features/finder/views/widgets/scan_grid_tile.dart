import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../core/services/file_system_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/timestamp_utils.dart';
import '../../../library/data/scan_model.dart';

class ScanGridTile extends StatelessWidget {
  const ScanGridTile({
    super.key,
    required this.scan,
    required this.onTap,
    this.onLongPress,
  });

  final Scan scan;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _ScanThumbnail(scan: scan),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scan.scanName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${scan.noOfPages} page${scan.noOfPages == 1 ? '' : 's'} · ${TimestampUtils.displayDate(scan.scanLastUpdateTime)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _ScanThumbnail extends StatefulWidget {
  const _ScanThumbnail({required this.scan});
  final Scan scan;

  @override
  State<_ScanThumbnail> createState() => _ScanThumbnailState();
}

class _ScanThumbnailState extends State<_ScanThumbnail> {
  Future<File?>? _firstPageFuture;

  @override
  void initState() {
    super.initState();
    _firstPageFuture = _resolveFirst();
  }

  Future<File?> _resolveFirst() async {
    if (widget.scan.pageNamesInOrder.isEmpty) return null;
    final fs = context.read<FileSystemService>();
    final dir = await fs.resolveAbsolute(widget.scan.scanPath);
    final f = File(p.join(dir, widget.scan.pageNamesInOrder.first));
    return await f.exists() ? f : null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<File?>(
      future: _firstPageFuture,
      builder: (_, snap) {
        final file = snap.data;
        if (file == null) {
          return Container(
            color: colors.surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(Icons.description_outlined,
                size: 36, color: colors.onSurfaceVariant),
          );
        }
        return Image.file(file, fit: BoxFit.cover);
      },
    );
  }
}
