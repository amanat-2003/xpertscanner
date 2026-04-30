import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../bouncy_tap.dart';
import '../drag_handle.dart';
import '../glass_container.dart';

/// Long-press menu for a custom folder in the Finder.
///
/// Mirrors the visual style of [ScanMoreBottomSheet] but exposes only the
/// two actions that apply to folders.
class FolderMoreBottomSheet extends StatelessWidget {
  final VoidCallback onRename;
  final VoidCallback onDelete;

  const FolderMoreBottomSheet({
    super.key,
    required this.onRename,
    required this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onRename,
    required VoidCallback onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassContainer(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: FolderMoreBottomSheet(onRename: onRename, onDelete: onDelete),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const DragHandle(),
          _tile(
            context,
            Icons.drive_file_rename_outline,
            'Rename Folder',
            primary,
            onRename,
          ),
          const Divider(),
          _tile(
            context,
            Icons.delete_outline,
            'Delete Folder',
            AppColors.error,
            onDelete,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return BouncyTap(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.pop(context);
        onTap();
      },
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: null,
      ),
    );
  }
}
