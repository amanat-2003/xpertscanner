import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

enum ButtonVariant { primary, secondary, danger, ghost }

class BouncyTapButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final WidgetStatesController? statesController;
  final ButtonStyle? style;
  final Clip clipBehavior;
  final ButtonVariant? variant;

  const BouncyTapButton({
    super.key,
    required this.child,
    this.onPressed,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.statesController,
    this.style,
    this.clipBehavior = Clip.none,
    this.variant,
  });

  @override
  State<BouncyTapButton> createState() => _BouncyTapButtonState();
}

class _BouncyTapButtonState extends State<BouncyTapButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (widget.onPressed != null || widget.onLongPress != null) {
      if (mounted) _scaleController.forward();
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    if (widget.onPressed != null || widget.onLongPress != null) {
      if (mounted) _scaleController.reverse();
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (widget.onPressed != null || widget.onLongPress != null) {
      if (mounted) _scaleController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (_, child) =>
            Transform.scale(scale: _scaleAnimation.value, child: child),
        child: _buildButton(context),
      ),
    );
  }

  Widget _buildButton(BuildContext context) {
    // If a custom style is provided, prioritize it over variant logic.
    if (widget.style != null || widget.variant == null) {
      return ElevatedButton(
        onPressed: widget.onPressed == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onPressed!.call();
              },
        onLongPress: widget.onLongPress,
        onHover: widget.onHover,
        onFocusChange: widget.onFocusChange,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        statesController: widget.statesController,
        clipBehavior: widget.clipBehavior,
        style: widget.style,
        child: widget.child,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (widget.variant!) {
      case ButtonVariant.primary:
        return ElevatedButton(
          onPressed: widget.onPressed == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!.call();
                },
          onLongPress: widget.onLongPress,
          onHover: widget.onHover,
          onFocusChange: widget.onFocusChange,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          statesController: widget.statesController,
          clipBehavior: widget.clipBehavior,
          // Use default elevated button style which defaults to primary
          child: widget.child,
        );

      case ButtonVariant.secondary:
        return OutlinedButton(
          onPressed: widget.onPressed == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!.call();
                },
          onLongPress: widget.onLongPress,
          onHover: widget.onHover,
          onFocusChange: widget.onFocusChange,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          statesController: widget.statesController,
          clipBehavior: widget.clipBehavior,
          style: OutlinedButton.styleFrom(
            foregroundColor: isDark
                ? AppColors.darkTextPrimary
                : AppColors.textPrimary,
            side: BorderSide(
              color: isDark ? AppColors.darkDivider : AppColors.divider,
            ),
          ),
          child: widget.child,
        );

      case ButtonVariant.danger:
        return ElevatedButton(
          onPressed: widget.onPressed == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!.call();
                },
          onLongPress: widget.onLongPress,
          onHover: widget.onHover,
          onFocusChange: widget.onFocusChange,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          statesController: widget.statesController,
          clipBehavior: widget.clipBehavior,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error.withValues(alpha: 0.1),
            foregroundColor: AppColors.error,
            elevation: 0,
          ),
          child: widget.child,
        );

      case ButtonVariant.ghost:
        return TextButton(
          onPressed: widget.onPressed == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!.call();
                },
          onLongPress: widget.onLongPress,
          onHover: widget.onHover,
          onFocusChange: widget.onFocusChange,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          statesController: widget.statesController,
          clipBehavior: widget.clipBehavior,
          style: TextButton.styleFrom(
            foregroundColor: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
          ),
          child: widget.child,
        );
    }
  }
}
