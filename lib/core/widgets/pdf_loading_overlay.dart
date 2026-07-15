import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_colors.dart';
import 'bouncy_tap_button.dart';
import 'glass_container.dart';

/// Full-screen loading overlay shown during PDF generation.
class PdfLoadingOverlay extends StatelessWidget {
  final VoidCallback onCancel;
  final ValueNotifier<String>? statusNotifier;

  const PdfLoadingOverlay({
    super.key,
    required this.onCancel,
    this.statusNotifier,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onCancel,
    ValueNotifier<String>? statusNotifier,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => PdfLoadingOverlay(
        onCancel: onCancel,
        statusNotifier: statusNotifier,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return PopScope(
      canPop: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: GlassContainer(
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                        LucideIcons.scanLine,
                        size: 52,
                        color: accentColor,
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(
                        begin: const Offset(0.85, 0.85),
                        end: const Offset(1.15, 1.15),
                        duration: 900.ms,
                        curve: Curves.easeInOut,
                      ),
                  const SizedBox(height: 20),
                  statusNotifier != null
                      ? ValueListenableBuilder<String>(
                          valueListenable: statusNotifier!,
                          builder: (_, status, _) => Text(
                            status,
                            textAlign: TextAlign.center,
                            style: Theme.of(
                              context,
                            ).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : Text(
                          'Generating PDF...',
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                  const SizedBox(height: 8),
                  Text(
                    'Please wait while your document is being processed.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  BouncyTapButton(
                    variant: ButtonVariant.ghost,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onCancel();
                    },
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
