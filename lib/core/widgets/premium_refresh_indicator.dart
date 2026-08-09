import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';

class PremiumRefreshIndicator extends StatelessWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final IndicatorController? controller;
  final Key? indicatorKey;

  const PremiumRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.controller,
    this.indicatorKey,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final bgColor = isDark ? AppColors.darkCard : AppColors.surface;

    return CustomRefreshIndicator(
      key: indicatorKey,
      onRefresh: onRefresh,
      controller: controller,
      builder: (context, child, indicatorController) {
        return AnimatedBuilder(
          animation: indicatorController,
          builder: (context, _) {
            final pullFraction = indicatorController.value.clamp(0.0, 1.0);
            
            return Stack(
              children: [
                // Push the content down smoothly
                Transform.translate(
                  offset: Offset(
                    0,
                    pullFraction * 40 * pullFraction, // smooth easing
                  ),
                  child: child,
                ),
                
                // Floating indicator drawn over the content
                Positioned(
                  top: MediaQuery.of(context).padding.top + 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Opacity(
                      opacity: pullFraction,
                      child: Transform.translate(
                        offset: Offset(0, pullFraction * 20),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: bgColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Transform.rotate(
                            // Slower rotation (1.5 full rotations instead of 4)
                            angle: indicatorController.value * 1.5 * 3.14159,
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: indicatorController.isLoading
                                  ? CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: accentColor,
                                    )
                                  : Icon(
                                      LucideIcons.refreshCw,
                                      size: 20,
                                      color: accentColor,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
      child: child,
    );
  }
}
