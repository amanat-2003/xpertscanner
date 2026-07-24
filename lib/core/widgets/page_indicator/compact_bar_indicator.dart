import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';

class CompactBarIndicator extends StatefulWidget {
  final int count;
  final int currentIndex;
  final void Function(int index, bool isDragging)? onPageSelected;

  const CompactBarIndicator({
    super.key,
    required this.count,
    required this.currentIndex,
    this.onPageSelected,
  });

  @override
  State<CompactBarIndicator> createState() => _CompactBarIndicatorState();
}

class _CompactBarIndicatorState extends State<CompactBarIndicator> {
  bool _isDragging = false;
  double _dragProgress = 0.0;
  int _lastHapticIndex = -1;
  final GlobalKey _trackKey = GlobalKey();

  @override
  void didUpdateWidget(covariant CompactBarIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && oldWidget.currentIndex != widget.currentIndex) {
      _lastHapticIndex = widget.currentIndex;
    }
  }

  void _handleDragDown(Offset localPosition) {
    setState(() {
      _isDragging = true;
    });
    _updateProgressFromPosition(localPosition);
  }

  void _handleDragUpdate(Offset localPosition) {
    _updateProgressFromPosition(localPosition);
  }

  void _handleDragEnd() {
    setState(() {
      _isDragging = false;
    });
  }

  void _updateProgressFromPosition(Offset localPosition) {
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

    setState(() {
      _dragProgress = progress;
    });

    if (newIndex != widget.currentIndex) {
      _triggerHaptics(newIndex);
      widget.onPageSelected?.call(newIndex, true); // true = isDragging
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
    final trackColor = isDark ? AppColors.darkDivider : AppColors.divider;
    final progress = widget.count == 0 ? 0.0 : (widget.currentIndex + 1) / widget.count;

    final barThickness = _isDragging ? 8.0 : 4.0;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanDown: (details) => _handleDragDown(details.localPosition),
              onPanUpdate: (details) => _handleDragUpdate(details.localPosition),
              onPanEnd: (_) => _handleDragEnd(),
              onPanCancel: () => _handleDragEnd(),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24), // Increased hit target
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final trackWidth = constraints.maxWidth;
                    
                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: [
                        // Background track
                        Container(
                          key: _trackKey,
                          width: double.infinity,
                          height: barThickness,
                          decoration: BoxDecoration(
                            color: trackColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        
                        // Active progress fill
                        AnimatedContainer(
                          duration: _isDragging ? Duration.zero : const Duration(milliseconds: 250),
                          width: trackWidth * progress,
                          height: barThickness,
                          decoration: BoxDecoration(
                            color: _isDragging ? activeColor.withValues(alpha: 0.8) : activeColor,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: _isDragging ? [
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.4),
                                blurRadius: 8,
                              )
                            ] : null,
                          ),
                        ),
                        
                        // Floating Tooltip
                        if (_isDragging)
                          Positioned(
                            left: _getTooltipLeftOffset(trackWidth),
                            top: -36, // Float above the bar
                            child: _buildTooltipPill(isDark, activeColor),
                          ),
                      ],
                    );
                  }
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 48,
            child: Text(
              '${widget.currentIndex + 1} / ${widget.count}',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  double _getTooltipLeftOffset(double trackWidth) {
    const tooltipApproxWidth = 36.0;
    // Attempt to center the tooltip on the current drag progress
    double idealLeft = (trackWidth * _dragProgress) - (tooltipApproxWidth / 2);
    // Clamp to prevent overflowing the edges
    return idealLeft.clamp(0.0, trackWidth - tooltipApproxWidth);
  }

  Widget _buildTooltipPill(bool isDark, Color activeColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activeColor.withValues(alpha: 0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        '${widget.currentIndex + 1}',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      ),
    );
  }
}
