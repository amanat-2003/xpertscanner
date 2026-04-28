import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Modal loading dialog with progress + Cancel button.
///
/// Pure UI — the parent passes [progress] (0..1, or null for indeterminate)
/// and [onCancel] which should kill the underlying isolate.
class CancellableLoadingOverlay extends StatelessWidget {
  const CancellableLoadingOverlay({
    super.key,
    required this.title,
    required this.onCancel,
    this.progress,
    this.message,
  });

  final String title;
  final double? progress; // null → indeterminate
  final String? message;
  final VoidCallback onCancel;

  /// Convenience: shows the overlay as a non-dismissible dialog.
  static Future<void> show(
    BuildContext context, {
    required String title,
    required VoidCallback onCancel,
    String? message,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: CancellableLoadingOverlay(
          title: title,
          onCancel: onCancel,
          message: message,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.lg),
            LinearProgressIndicator(value: progress),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                message!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: onCancel, child: const Text('Cancel')),
      ],
    );
  }
}
