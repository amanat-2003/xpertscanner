import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Tile representing a scan directory in the Finder.
class ScanTile extends StatelessWidget {
  final String scanUuid;
  final VoidCallback onTap;

  const ScanTile({super.key, required this.scanUuid, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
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
              Icons.description_outlined,
              size: 44,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              scanUuid.length > 8 ? '${scanUuid.substring(0, 8)}...' : scanUuid,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
