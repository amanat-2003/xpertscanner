import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Full-screen loading overlay shown during PDF generation.
/// Provides a cancel button to kill the isolate.
class PdfLoadingOverlay extends StatelessWidget {
  final VoidCallback onCancel;

  const PdfLoadingOverlay({super.key, required this.onCancel});

  /// Show as a modal dialog (non-dismissible by back button).
  static Future<void> show(
    BuildContext context, {
    required VoidCallback onCancel,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PdfLoadingOverlay(onCancel: onCancel),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Center(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 48),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 20),
                const Text(
                  'Generating PDF...',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please wait while your document is being processed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () {
                    onCancel();
                    Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
