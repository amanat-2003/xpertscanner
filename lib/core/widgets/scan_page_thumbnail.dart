import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

/// Thumbnail of a single scanned page with selection overlay + per-page
/// bin icon (top-right). The bin appears when [onDelete] is non-null and
/// the tile is NOT in selection mode.
class ScanPageThumbnail extends StatelessWidget {
  final String imagePath;
  final int pageIndex;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDelete;

  const ScanPageThumbnail({
    super.key,
    required this.imagePath,
    required this.pageIndex,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedScale(
        scale: isSelected ? AppConstants.thumbnailScalePushIn : 1.0,
        duration: AppConstants.animationDurationStandard,
        curve: Curves.easeOutCubic,
        child: Stack(
          children: [
            // ── Image ──
            Positioned.fill(
              child: AnimatedContainer(
                duration: AppConstants.animationDurationStandard,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.divider,
                    width: isSelected ? 2.5 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        File(imagePath),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        cacheWidth: 300,
                        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                          if (wasSynchronouslyLoaded || frame != null) {
                            return child;
                          }
                          return Shimmer.fromColors(
                            baseColor: isDark ? Colors.grey[800]! : Colors.grey[300]!,
                            highlightColor: isDark ? Colors.grey[700]! : Colors.grey[100]!,
                            child: Container(
                              color: Colors.white,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: isDark ? AppColors.darkSurfaceVar : AppColors.surfaceVariant,
                            child: Center(
                              child: Icon(
                                LucideIcons.imageOff,
                                color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                                size: 32,
                              ),
                            ),
                          );
                        },
                      ),
                      // Subtle dark overlay when selected
                      AnimatedOpacity(
                        opacity: isSelected ? AppConstants.thumbnailOverlayOpacity : 0.0,
                        duration: AppConstants.animationDurationStandard,
                        child: Container(color: Colors.black),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Page number badge ──
            Positioned(
              bottom: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${pageIndex + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            // ── Selection checkmark ──
            Positioned(
              top: 4,
              right: 4,
              child: AnimatedScale(
                scale: isSelected ? 1.0 : 0.0,
                duration: AppConstants.animationDurationStandard,
                curve: Curves.elasticOut,
                child: AnimatedOpacity(
                  opacity: isSelected ? 1.0 : 0.0,
                  duration: AppConstants.animationDurationFast,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.check, color: Colors.white, size: 16),
                  ),
                ),
              ),
            ),

            // ── Per-page bin icon (only outside selection mode) ──
            if (onDelete != null && !isSelectionMode)
              Positioned(
                top: 4,
                right: 4,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onDelete,
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
