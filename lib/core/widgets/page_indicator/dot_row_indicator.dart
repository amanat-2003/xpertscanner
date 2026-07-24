import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';

class DotRowIndicator extends StatefulWidget {
  final int count;
  final int currentIndex;
  final void Function(int index, bool isDragging)? onPageSelected;

  const DotRowIndicator({
    super.key,
    required this.count,
    required this.currentIndex,
    this.onPageSelected,
  });

  @override
  State<DotRowIndicator> createState() => _DotRowIndicatorState();
}

class _DotRowIndicatorState extends State<DotRowIndicator> {
  bool _isDragging = false;
  int _lastHapticIndex = -1;
  final GlobalKey _trackKey = GlobalKey();

  @override
  void didUpdateWidget(covariant DotRowIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && oldWidget.currentIndex != widget.currentIndex) {
      _lastHapticIndex = widget.currentIndex;
    }
  }

  void _handleDragDown(Offset localPosition) {
    setState(() {
      _isDragging = true;
    });
    _updateProgressFromPosition(localPosition, false);
  }

  void _handleDragUpdate(Offset localPosition) {
    _updateProgressFromPosition(localPosition, true);
  }

  void _handleDragEnd() {
    setState(() {
      _isDragging = false;
    });
  }

  void _updateProgressFromPosition(Offset localPosition, bool isDragging) {
    final RenderBox? renderBox = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final width = renderBox.size.width;
    if (width <= 0) return;

    // Clamp progress between 0 and 1
    double progress = (localPosition.dx / width).clamp(0.0, 1.0);
    
    // Convert to index
    int newIndex = (progress * widget.count).floor();
    if (newIndex >= widget.count) {
      newIndex = widget.count - 1;
    }

    if (newIndex != widget.currentIndex) {
      _triggerHaptics(newIndex);
      widget.onPageSelected?.call(newIndex, isDragging);
    }
  }
  
  void _triggerHaptics(int newIndex) {
    if (newIndex == _lastHapticIndex) return;
    
    if (newIndex == 0 || newIndex == widget.count - 1) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    _lastHapticIndex = newIndex;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final inactiveColor = isDark ? AppColors.darkDivider : AppColors.divider;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: (details) => _handleDragDown(details.localPosition),
      onPanUpdate: (details) => _handleDragUpdate(details.localPosition),
      onPanEnd: (_) => _handleDragEnd(),
      onPanCancel: () => _handleDragEnd(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Row(
          key: _trackKey,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: List.generate(widget.count, (index) {
            final isActive = index == widget.currentIndex;
            final isNearActive = (index - widget.currentIndex).abs() == 1;
            
            // Slightly enlarge the active dot if dragging
            double width = isActive ? 24.0 : 8.0;
            if (_isDragging && isActive) width = 28.0;
            
            double height = 8.0;
            if (_isDragging && isActive) height = 10.0;
            if (_isDragging && isNearActive) height = 9.0;
            
            return AnimatedContainer(
              duration: _isDragging ? const Duration(milliseconds: 100) : const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: width,
              height: height,
              decoration: BoxDecoration(
                color: isActive 
                    ? (_isDragging ? activeColor.withValues(alpha: 0.8) : activeColor) 
                    : inactiveColor,
                borderRadius: BorderRadius.circular(height / 2),
                boxShadow: (isActive && _isDragging) ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.4),
                    blurRadius: 6,
                  )
                ] : null,
              ),
            );
          }),
        ),
      ),
    );
  }
}
