import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Animated page indicator. Renders dots when they fit, falls back to a
/// compact track + "n / total" label when the count would overflow the
/// available width.
///
/// Used by onboarding and the scan-detail page viewer.
class PageIndicator extends StatelessWidget {
  final int count;
  final int currentIndex;

  /// Compact mode kicks in when individual dots would not fit; tweak via the
  /// [maxDots] threshold (uses LayoutBuilder regardless to honor real width).
  final int maxDots;

  const PageIndicator({
    super.key,
    required this.count,
    required this.currentIndex,
    this.maxDots = 20,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        const inactiveDot = 8.0;
        const activeDot = 24.0;
        const horizontalMargin = 4.0;

        // Worst-case width: every dot active = activeDot, plus margins.
        final dotsRequiredWidth =
            count * (inactiveDot + horizontalMargin * 2) +
                (activeDot - inactiveDot);

        final fits = count <= maxDots && dotsRequiredWidth <= constraints.maxWidth;

        if (fits) return _DotRow(count: count, currentIndex: currentIndex);
        return _CompactBar(count: count, currentIndex: currentIndex);
      },
    );
  }
}

class _DotRow extends StatelessWidget {
  final int count;
  final int currentIndex;
  const _DotRow({required this.count, required this.currentIndex});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final inactiveColor = isDark ? AppColors.darkDivider : AppColors.divider;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == currentIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isActive ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

class _CompactBar extends StatelessWidget {
  final int count;
  final int currentIndex;
  const _CompactBar({required this.count, required this.currentIndex});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final trackColor = isDark ? AppColors.darkDivider : AppColors.divider;
    final progress = count == 0 ? 0.0 : (currentIndex + 1) / count;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 250),
                tween: Tween(begin: progress, end: progress),
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value.clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: trackColor,
                  valueColor: AlwaysStoppedAnimation(activeColor),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${currentIndex + 1} / $count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
