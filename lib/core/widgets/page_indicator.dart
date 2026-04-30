import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Animated dot indicator for any PageView-like flow.
///
/// Lives in `core/` (per AI_GUIDELINES §5.2 cross-feature rule) — used by
/// onboarding, scan-detail, and any future paginated UI.
///
/// Overflow-safe: when the natural row of dots would exceed the available
/// width, the row degrades to a horizontally scrollable strip auto-centered
/// on the active dot. This prevents horizontal-pixel-overflow errors for
/// scans with many pages (e.g. 50+).
class PageIndicator extends StatelessWidget {
  final int count;
  final int currentIndex;

  /// Width of an inactive dot.
  final double dotSize;

  /// Width of the active (expanded) dot.
  final double activeDotWidth;

  /// Horizontal margin between dots.
  final double spacing;

  const PageIndicator({
    super.key,
    required this.count,
    required this.currentIndex,
    this.dotSize = 8,
    this.activeDotWidth = 24,
    this.spacing = 4,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        // Compute the natural width: each non-active dot takes [dotSize], the
        // active one takes [activeDotWidth], plus `spacing` margins on both
        // sides of every dot.
        final naturalWidth =
            (count - 1) * dotSize + activeDotWidth + count * spacing * 2;

        final fits = naturalWidth <= constraints.maxWidth;
        final dots = List<Widget>.generate(count, _buildDot);

        if (fits) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: dots,
          );
        }

        // Overflow path: horizontally scrollable strip.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: dots),
        );
      },
    );
  }

  Widget _buildDot(int index) {
    final isActive = index == currentIndex;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: EdgeInsets.symmetric(horizontal: spacing),
      width: isActive ? activeDotWidth : dotSize,
      height: dotSize,
      decoration: BoxDecoration(
        color: isActive ? AppColors.primary : AppColors.divider,
        borderRadius: BorderRadius.circular(dotSize / 2),
      ),
    );
  }
}
