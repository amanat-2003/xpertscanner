import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../library/models/scan_model.dart';
import '../../models/folder_model.dart';

/// Tile representing a custom folder. Doubles as a [DragTarget] so scans
/// can be dropped onto it to be moved into the folder.
class FolderTile extends StatelessWidget {
  final FolderModel folder;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Called with the dragged scan when it is dropped here.
  final void Function(ScanModel scan)? onScanDropped;

  const FolderTile({
    super.key,
    required this.folder,
    required this.onTap,
    this.onLongPress,
    this.onScanDropped,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<ScanModel>(
      onWillAcceptWithDetails: (details) =>
          onScanDropped != null && details.data.folderId != folder.id,
      onAcceptWithDetails: (details) => onScanDropped?.call(details.data),
      builder: (context, candidate, rejected) {
        final isHover = candidate.isNotEmpty;
        return _Tile(
          folderName: folder.folderName,
          highlight: isHover,
          onTap: onTap,
          onLongPress: onLongPress,
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final String folderName;
  final bool highlight;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _Tile({
    required this.folderName,
    required this.highlight,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final borderColor = highlight
        ? accentColor
        : (isDark ? AppColors.darkDivider : AppColors.divider);

    return BouncyTap(
      onTap: onTap,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: highlight
                ? accentColor.withValues(alpha: 0.08)
                : (isDark ? AppColors.darkCard : AppColors.surface),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: highlight ? 2 : 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.folder, size: 44, color: accentColor),
              const SizedBox(height: 8),
              Text(
                folderName,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
