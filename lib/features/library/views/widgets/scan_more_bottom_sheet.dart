import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_spacing.dart';

/// Symbolic action enum returned by the More bottom sheet. The Library
/// screen interprets the result and runs the appropriate flow.
enum ScanMoreAction {
  sharePdf,
  saveToGallery,
  delete,
  edit,
  rename,
  move,
  setPassword,
  signDoc,
  print,
}

class ScanMoreBottomSheet extends StatelessWidget {
  const ScanMoreBottomSheet({super.key});

  static Future<ScanMoreAction?> show(BuildContext context) {
    return showModalBottomSheet<ScanMoreAction>(
      context: context,
      showDragHandle: true,
      builder: (_) => const ScanMoreBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Tile(
              icon: Icons.ios_share,
              label: AppStrings.sharePdf,
              action: ScanMoreAction.sharePdf,
            ),
            _Tile(
              icon: Icons.image_outlined,
              label: AppStrings.saveImagesToGallery,
              action: ScanMoreAction.saveToGallery,
            ),
            _Tile(
              icon: Icons.edit_outlined,
              label: AppStrings.editScan,
              action: ScanMoreAction.edit,
            ),
            _Tile(
              icon: Icons.drive_file_rename_outline,
              label: AppStrings.rename,
              action: ScanMoreAction.rename,
            ),
            _Tile(
              icon: Icons.drive_file_move_outline,
              label: AppStrings.move,
              action: ScanMoreAction.move,
            ),
            const Divider(height: 1),
            _Tile(
              icon: Icons.lock_outline,
              label: AppStrings.setPassword,
              action: ScanMoreAction.setPassword,
              disabled: true,
            ),
            _Tile(
              icon: Icons.draw_outlined,
              label: AppStrings.signThisDoc,
              action: ScanMoreAction.signDoc,
              disabled: true,
            ),
            _Tile(
              icon: Icons.print_outlined,
              label: AppStrings.print,
              action: ScanMoreAction.print,
              disabled: true,
            ),
            const Divider(height: 1),
            _Tile(
              icon: Icons.delete_outline,
              label: AppStrings.delete,
              action: ScanMoreAction.delete,
              destructive: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.action,
    this.destructive = false,
    this.disabled = false,
  });

  final IconData icon;
  final String label;
  final ScanMoreAction action;
  final bool destructive;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Color? color;
    if (destructive) color = colors.error;
    if (disabled) color = colors.onSurfaceVariant;
    return ListTile(
      enabled: !disabled,
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      onTap: () => Navigator.of(context).pop(action),
    );
  }
}
