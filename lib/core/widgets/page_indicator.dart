import 'package:flutter/material.dart';
import 'page_indicator/compact_bar_indicator.dart';
import 'page_indicator/dot_row_indicator.dart';

export 'page_indicator/compact_bar_indicator.dart';
export 'page_indicator/dot_row_indicator.dart';

/// Animated page indicator. Renders dots when they fit, falls back to a
/// compact track + "n / total" label when the count would overflow the
/// available width.
///
/// Used by onboarding and the scan-detail page viewer.
class PageIndicator extends StatelessWidget {
  final int count;
  final int currentIndex;
  final void Function(int index, bool isDragging)? onPageSelected;

  /// Compact mode kicks in when individual dots would not fit; tweak via the
  /// [maxDots] threshold (uses LayoutBuilder regardless to honor real width).
  final int maxDots;

  const PageIndicator({
    super.key,
    required this.count,
    required this.currentIndex,
    this.onPageSelected,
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

        // Add 32px of extra padding for safe measure in DotRowIndicator layout
        final fits = count <= maxDots && (dotsRequiredWidth + 32) <= constraints.maxWidth;

        if (fits) {
          return DotRowIndicator(
            count: count, 
            currentIndex: currentIndex,
            onPageSelected: onPageSelected,
          );
        }
        
        return CompactBarIndicator(
          count: count, 
          currentIndex: currentIndex,
          onPageSelected: onPageSelected,
        );
      },
    );
  }
}
