import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';

/// Tile representing a custom folder in the Finder.
///
/// Supports both grid and list layouts. Long-press is wired by the parent
/// (so it can choose between rename/delete bottom sheet vs nothing).
class FolderTile extends StatelessWidget {
  final String folderName;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Visual flag — when true, the tile renders with a subtle outline ring
  /// (used by the parent during a drag-over hover state).
  final bool isHighlighted;

  /// When false, renders as a list-row instead of grid-tile.
  final bool isGrid;

  const FolderTile({
    super.key,
    required this.folderName,
    required this.onTap,
    this.onLongPress,
    this.isHighlighted = false,
    this.isGrid = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;

    final body = isGrid ? _grid(isDark, accent) : _list(isDark, accent);

    return BouncyTap(
      onTap: onTap,
      child: GestureDetector(onLongPress: onLongPress, child: body),
    );
  }

  Widget _grid(bool isDark, Color accent) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHighlighted
            ? accent.withValues(alpha: 0.18)
            : (isDark ? AppColors.darkCard : AppColors.surface),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlighted
              ? accent
              : (isDark ? AppColors.darkDivider : AppColors.divider),
          width: isHighlighted ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_rounded, size: 44, color: accent),
          const SizedBox(height: 8),
          Text(
            folderName,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _list(bool isDark, Color accent) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: isHighlighted
            ? accent.withValues(alpha: 0.18)
            : (isDark ? AppColors.darkCard : AppColors.surface),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlighted
              ? accent
              : (isDark ? AppColors.darkDivider : AppColors.divider),
          width: isHighlighted ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.folder_rounded, size: 32, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              folderName,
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
