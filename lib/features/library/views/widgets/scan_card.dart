import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/scan_thumbnail.dart';
import '../../models/scan_model.dart';

/// Premium scan card with Hero transition, drop shadow, thumbnail strip,
/// and bouncy micro-interactions.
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

    return Hero(
      tag: 'scan-card-${scan.id}',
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
                    // Leading thumbnail (1st page preview) — replaces the
                    // generic PDF icon to give each card a unique visual.
                    ScanThumbnail(
                      scan: scan,
                      width: 56,
                      height: 72,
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
                    // ── More button ──
                    BouncyTap(
                      onTap: onMore,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: (isDark
                                  ? AppColors.darkSurfaceVar
                                  : AppColors.surfaceVariant)
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),

                if (isExpanded) ...[
                  // ── Folder path ──
                  if (scan.folderName != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.folder_outlined,
                          size: 14,
                          color: isDark
                              ? AppColors.darkTextHint
                              : AppColors.textHint,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          scan.folderName!,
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

                  // ── Thumbnail strip (first 3 pages) ──
                  if (scan.pageNamesInOrder.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _ThumbnailStrip(scan: scan),
                  ],
                ],

                const SizedBox(height: 12),

                // ── Action chips ──
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ActionChip(
                      icon: Icons.share_outlined,
                      label: 'Share PDF',
                      color: accentColor,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSharePdf();
                      },
                    ),
                    _ActionChip(
                      icon: Icons.save_alt_outlined,
                      label: 'Save Images',
                      color: accentColor,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSaveToGallery();
                      },
                    ),
                    _ActionChip(
                      icon: Icons.delete_outline_rounded,
                      label: 'Delete',
                      color: AppColors.error,
                      onTap: () {
                        HapticFeedback.mediumImpact();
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
    );
  }
}

/// Horizontal strip of the first 3 page thumbnails for the expanded card.
/// Reads pre-generated thumbnails via [ScanThumbnail] (with full-image
/// fallback for older scans).
class _ThumbnailStrip extends StatelessWidget {
  final ScanModel scan;
  const _ThumbnailStrip({required this.scan});

  @override
  Widget build(BuildContext context) {
    final count = scan.pageNamesInOrder.take(3).length;
    return SizedBox(
      height: 80,
      child: Row(
        children: List.generate(count, (i) {
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < count - 1 ? 6 : 0),
              child: ScanThumbnail(
                scan: scan,
                pageIndex: i,
                fit: BoxFit.cover,
              ),
            ),
          );
        }),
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
