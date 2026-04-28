import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/scan_model.dart';

/// Expanded card for the most recent (featured) scan, and compact card
/// for other scans. Shows minimal actions: Share PDF, Save to Gallery,
/// Delete, and More.
class ScanCard extends StatelessWidget {
  final ScanModel scan;
  final bool isExpanded;
  final VoidCallback onSharePdf;
  final VoidCallback onSaveToGallery;
  final VoidCallback onDelete;
  final VoidCallback onMore;

  const ScanCard({
    super.key,
    required this.scan,
    this.isExpanded = false,
    required this.onSharePdf,
    required this.onSaveToGallery,
    required this.onDelete,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──
            Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: AppColors.primary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scan.scanName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${scan.noOfPages} page(s)  •  ${_formatDate(scan.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (isExpanded) ...[
              const SizedBox(height: 14),
              // ── Folder path ──
              if (scan.folderName != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.folder_outlined,
                        size: 16,
                        color: AppColors.textHint,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        scan.folderName!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textHint,
                        ),
                      ),
                    ],
                  ),
                ),
            ],

            const SizedBox(height: 10),

            // ── Action row ──
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ActionChip(
                        icon: Icons.share_outlined,
                        label: 'Share PDF',
                        onTap: onSharePdf,
                      ),
                      _ActionChip(
                        icon: Icons.save_alt_outlined,
                        label: 'Save Images',
                        onTap: onSaveToGallery,
                      ),
                      _ActionChip(
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        color: AppColors.error,
                        onTap: onDelete,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.more_horiz,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: onMore,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

/// Small tappable chip for scan actions.
class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
