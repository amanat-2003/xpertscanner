import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../core/services/file_system_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/timestamp_utils.dart';
import '../../data/scan_model.dart';

class ScanListTile extends StatelessWidget {
  const ScanListTile({
    super.key,
    required this.scan,
    required this.onTap,
    required this.onMore,
  });

  final Scan scan;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: SizedBox(
          width: 48,
          height: 60,
          child: _Thumb(scan: scan),
        ),
      ),
      title: Text(scan.scanName,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${scan.noOfPages} page${scan.noOfPages == 1 ? '' : 's'} · ${TimestampUtils.displayDate(scan.scanLastUpdateTime)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        icon: const Icon(Icons.more_horiz),
        onPressed: onMore,
      ),
      onTap: onTap,
    );
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb({required this.scan});
  final Scan scan;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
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
                size: 20, color: colors.onSurfaceVariant),
          );
        }
        return Image.file(file, fit: BoxFit.cover);
      },
    );
  }
}
