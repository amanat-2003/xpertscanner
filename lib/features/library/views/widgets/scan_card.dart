import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/scan_thumbnail_v2.dart';
import '../../../backup/widgets/sync_button.dart';
import '../../../finder/providers/finder_provider.dart';
import '../../models/scan_model.dart';

/// Premium scan card with Hero transition, drop shadow, and bouncy micro-interactions.
/// When [isExpanded] (the featured/first card), the leading thumbnail is larger.
class ScanCard extends StatelessWidget {
  final ScanModel scan;
  final bool isExpanded;
  final VoidCallback onSharePdf;
  final VoidCallback onSaveToGallery;
  final VoidCallback onDelete;
  final VoidCallback onMore;
  final VoidCallback? onTap;

  const ScanCard({
    super.key,
    required this.scan,
    this.isExpanded = false,
    required this.onSharePdf,
    required this.onSaveToGallery,
    required this.onDelete,
    required this.onMore,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final folderName =
        context.watch<FinderProvider>().folderNameFor(scan.folderId);

    return Hero(
      tag: 'scan-card-${scan.id}',
      // Material(transparency) prevents text from showing yellow underlines
      // during the Hero flight animation.
      child: Material(
        type: MaterialType.transparency,
        child: BouncyTap(
          scaleFactor: 0.97,
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.card,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ──
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Featured card gets a larger square thumbnail (100×100).
                      ScanThumbnailV2(
                        scan: scan,
                        width: isExpanded ? 100 : 56,
                        height: isExpanded ? 100 : 72,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              scan.scanName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${scan.noOfPages} page${scan.noOfPages == 1 ? '' : 's'}  ·  ${DateFormat('MMM d').format(scan.createdAt)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // ── Sync button ──
                      SyncButton(scan: scan),
                      const SizedBox(width: 8),
                      // ── More button ──
                      BouncyTap(
                        onTap: onMore,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color:
                                (isDark
                                        ? AppColors.darkSurfaceVar
                                        : AppColors.surfaceVariant)
                                    .withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            LucideIcons.moreHorizontal,
                            size: 18,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (isExpanded && folderName != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.folder,
                          size: 14,
                          color: isDark
                              ? AppColors.darkTextHint
                              : AppColors.textHint,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          folderName,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextHint
                                : AppColors.textHint,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),

                  // ── Action chips ──
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ActionChip(
                        icon: LucideIcons.share2,
                        label: 'Share PDF',
                        color: accentColor,
                        onTap: () {
                          onSharePdf();
                        },
                      ),
                      _ActionChip(
                        icon: LucideIcons.download,
                        label: 'Save Images',
                        color: accentColor,
                        onTap: () {
                          onSaveToGallery();
                        },
                      ),
                      _ActionChip(
                        icon: LucideIcons.trash2,
                        label: 'Delete',
                        color: AppColors.error,
                        onTap: () {
                          onDelete();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
