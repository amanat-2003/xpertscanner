import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// A frosted-glass container using [BackdropFilter].
/// Auto-selects light/dark tint based on current theme brightness.
/// Falls back to a solid semi-transparent color when animations are disabled.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double blur;
  final Color? tintColor;
  final Color? borderColor;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const GlassContainer({
    super.key,
    required this.child,
    this.blur = 16.0,
    this.tintColor,
    this.borderColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveTint =
        tintColor ?? (isDark ? AppColors.glassDark : AppColors.glassLight);
    final effectiveBorder =
        borderColor ??
        (isDark ? AppColors.glassBorderDark : AppColors.glassBorderLight);

    final disableAnimations = MediaQuery.of(context).disableAnimations;

    Widget container = Container(
      decoration: BoxDecoration(
        color: disableAnimations
            ? effectiveTint.withValues(alpha: 0.9)
            : effectiveTint,
        borderRadius: borderRadius,
        border: Border.all(color: effectiveBorder, width: 1),
      ),
      padding: padding,
      child: child,
    );

    if (!disableAnimations) {
      container = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: container,
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Container(
          margin: margin,
          child: container,
        ),
      ),
    );
  }
}
