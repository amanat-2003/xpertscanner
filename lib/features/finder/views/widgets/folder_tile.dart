import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Tile representing a custom folder in the Finder.
class FolderTile extends StatelessWidget {
  final String folderName;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const FolderTile({
    super.key,
    required this.folderName,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.folder_rounded,
              size: 44,
              color: AppColors.primary,
            ),
            const SizedBox(height: 8),
            Text(
              folderName,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
