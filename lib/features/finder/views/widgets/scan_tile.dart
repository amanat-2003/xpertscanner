import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/models/scan_model.dart';
import '../../../../core/services/scan_actions_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/scan_thumbnail.dart';

/// Tile representing a scan directory in the Finder.
///
/// Renders the real scan name + cached thumbnail (1st page) instead of the
/// raw on-disk UUID. Tap opens Scan Detail. Long-press opens the shared
/// "More" sheet from [ScanActionsService] (rename / move / delete / share /
/// save-to-gallery).
class ScanTile extends StatelessWidget {
  final ScanModel? scan;

  /// Fallback label when no [ScanModel] match exists for this disk dir
  /// (e.g. orphaned local files). Usually the directory's UUID.
  final String fallbackLabel;
  final VoidCallback onTap;

  /// When false, renders as a list-row instead of grid-tile.
  final bool isGrid;

  const ScanTile({
    super.key,
    required this.scan,
    required this.fallbackLabel,
    required this.onTap,
    this.isGrid = true,
  });

  void _onLongPress(BuildContext context) {
    if (scan == null) return;
    HapticFeedback.mediumImpact();
    ScanActionsService.openMoreSheet(context, scan!);
  }

  @override
  Widget build(BuildContext context) {
    final s = scan;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = s?.scanName ?? _shortenUuid(fallbackLabel);

    final body = isGrid
        ? _GridBody(scan: s, label: label, isDark: isDark)
        : _ListBody(scan: s, label: label, isDark: isDark);

    return GestureDetector(
      onLongPress: () => _onLongPress(context),
      child: BouncyTap(onTap: onTap, child: body),
    );
  }

  static String _shortenUuid(String uuid) =>
      uuid.length > 8 ? '${uuid.substring(0, 8)}…' : uuid;
}

class _GridBody extends StatelessWidget {
  final ScanModel? scan;
  final String label;
  final bool isDark;

  const _GridBody({
    required this.scan,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkDivider : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: scan != null
                ? ScanThumbnail(
                    scanPath: scan!.scanPath,
                    pageNamesInOrder: scan!.pageNamesInOrder,
                  )
                : const _PlaceholderIcon(),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ListBody extends StatelessWidget {
  final ScanModel? scan;
  final String label;
  final bool isDark;

  const _ListBody({
    required this.scan,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkDivider : AppColors.divider,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: scan != null
                ? ScanThumbnail(
                    scanPath: scan!.scanPath,
                    pageNamesInOrder: scan!.pageNamesInOrder,
                  )
                : const _PlaceholderIcon(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (scan != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${scan!.noOfPages} page${scan!.noOfPages == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: isDark ? AppColors.darkTextHint : AppColors.textHint,
          ),
        ],
      ),
    );
  }
}

class _PlaceholderIcon extends StatelessWidget {
  const _PlaceholderIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.description_outlined,
        size: 28,
        color: AppColors.textHint,
      ),
    );
  }
}
