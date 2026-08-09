import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:just_the_tooltip/just_the_tooltip.dart';
import '../../providers/tutorial_provider.dart';
import '../../../../core/theme/app_colors.dart';

class TutorialHighlight extends StatefulWidget {
  final Widget child;
  final TutorialTask? targetTask;
  final List<TutorialTask>? targetTasks;
  final BorderRadius? borderRadius;
  final String? tooltipMessage;
  final bool enabled;

  const TutorialHighlight({
    super.key,
    required this.child,
    this.targetTask,
    this.targetTasks,
    this.borderRadius,
    this.tooltipMessage,
    this.enabled = true,
  });

  @override
  State<TutorialHighlight> createState() => _TutorialHighlightState();
}

class _TutorialHighlightState extends State<TutorialHighlight> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final JustTheController _tooltipController = JustTheController();
  TutorialTask? _lastActiveTask;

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
        if (!widget.enabled) {
          return widget.child;
        }

        final tasks = widget.targetTasks ?? (widget.targetTask != null ? [widget.targetTask!] : []);
        final isActive = tasks.contains(tutorial.activeTask);
        
        if (!isActive) {
          _lastActiveTask = null; // Reset when inactive
          return widget.child;
        }

        // Show tooltip automatically if the task just became active
        if (widget.tooltipMessage != null && _lastActiveTask != tutorial.activeTask) {
          _lastActiveTask = tutorial.activeTask;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              try {
                _tooltipController.showTooltip(immediately: false);
              } catch (_) {}
            }
          });
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

        final animatedChild = AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Transform.scale(
              scale: 1.0 + (_controller.value * 0.05), // Subtle scale pulse
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: widget.borderRadius ?? BorderRadius.circular(12),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.5 + (_controller.value * 0.5)),
                    width: 2.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.4 + (_controller.value * 0.4)),
                      blurRadius: 15 + (_controller.value * 15),
                      spreadRadius: 2 + (_controller.value * 5),
                    ),
                  ],
                ),
                child: widget.child,
              ),
            );
          },
        );

        if (widget.tooltipMessage != null) {
          return JustTheTooltip(
            controller: _tooltipController,
            content: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                widget.tooltipMessage!,
                style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
            backgroundColor: accentColor,
            tailLength: 10,
            tailBaseWidth: 14,
            isModal: false,
            barrierDismissible: false,
            triggerMode: TooltipTriggerMode.manual,
            child: animatedChild,
          );
        }

        return animatedChild;
      },
    );
  }
}
