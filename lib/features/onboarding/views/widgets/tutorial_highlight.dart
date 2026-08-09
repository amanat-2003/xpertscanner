import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/tutorial_provider.dart';
import '../../../../core/theme/app_colors.dart';

class TutorialHighlight extends StatefulWidget {
  final Widget child;
  final TutorialTask targetTask;
  final BorderRadius? borderRadius;

  const TutorialHighlight({
    super.key,
    required this.child,
    required this.targetTask,
    this.borderRadius,
  });

  @override
  State<TutorialHighlight> createState() => _TutorialHighlightState();
}

class _TutorialHighlightState extends State<TutorialHighlight> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TutorialProvider>(
      builder: (context, tutorial, _) {
        final isActive = tutorial.activeTask == widget.targetTask;
        
        if (!isActive) {
          return widget.child;
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Container(
              decoration: BoxDecoration(
                borderRadius: widget.borderRadius ?? BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.3 + (_controller.value * 0.4)),
                    blurRadius: 10 + (_controller.value * 10),
                    spreadRadius: 2 + (_controller.value * 4),
                  ),
                ],
              ),
              child: widget.child,
            );
          },
        );
      },
    );
  }
}
