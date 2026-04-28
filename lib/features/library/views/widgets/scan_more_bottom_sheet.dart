import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Bottom sheet with all available actions for a scan.
class ScanMoreBottomSheet extends StatelessWidget {
  final VoidCallback onSharePdf;
  final VoidCallback onSaveToGallery;
  final VoidCallback onEditScan;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final ScrollController? scrollController;

  const ScanMoreBottomSheet({
    super.key,
    required this.onSharePdf,
    required this.onSaveToGallery,
    required this.onEditScan,
    required this.onRename,
    required this.onMove,
    required this.onDelete,
    this.scrollController,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onSharePdf,
    required VoidCallback onSaveToGallery,
    required VoidCallback onEditScan,
    required VoidCallback onRename,
    required VoidCallback onMove,
    required VoidCallback onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.25,
        maxChildSize: 0.95,
        builder: (context, controller) => Container(
          decoration: BoxDecoration(
            color:
                Theme.of(context).bottomSheetTheme.backgroundColor ??
                Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: ScanMoreBottomSheet(
            onSharePdf: onSharePdf,
            onSaveToGallery: onSaveToGallery,
            onEditScan: onEditScan,
            onRename: onRename,
            onMove: onMove,
            onDelete: onDelete,
            scrollController: controller,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        controller: scrollController,
        shrinkWrap: true,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textHint.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          _tile(Icons.share_outlined, 'Share PDF', onSharePdf, context),
          _tile(
            Icons.save_alt_outlined,
            'Save Images to Gallery',
            onSaveToGallery,
            context,
          ),
          _tile(Icons.edit_outlined, 'Edit Scan', onEditScan, context),
          _tile(Icons.drive_file_rename_outline, 'Rename', onRename, context),
          _tile(Icons.drive_file_move_outlined, 'Move', onMove, context),
          const Divider(),
          // YET TO COME items
          _tile(
            Icons.lock_outline,
            'Set Password',
            null,
            context,
            isDisabled: true,
          ),
          _tile(
            Icons.draw_outlined,
            'Sign This Doc',
            null,
            context,
            isDisabled: true,
          ),
          _tile(Icons.print_outlined, 'Print', null, context, isDisabled: true),
          const Divider(),
          _tile(
            Icons.delete_outline,
            'Delete',
            onDelete,
            context,
            color: AppColors.error,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _tile(
    IconData icon,
    String label,
    VoidCallback? onTap,
    BuildContext context, {
    Color? color,
    bool isDisabled = false,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: isDisabled
            ? AppColors.textHint
            : (color ?? AppColors.textPrimary),
      ),
      title: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: isDisabled
                  ? AppColors.textHint
                  : (color ?? AppColors.textPrimary),
            ),
          ),
          if (isDisabled) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.textHint.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'COMING SOON',
                style: TextStyle(fontSize: 9, color: AppColors.textHint),
              ),
            ),
          ],
        ],
      ),
      onTap: isDisabled
          ? null
          : () {
              Navigator.pop(context);
              onTap?.call();
            },
    );
  }
}
