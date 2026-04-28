import 'package:flutter/material.dart';

/// Reusable delete confirmation dialog.
class DeleteConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;

  const DeleteConfirmationDialog({
    super.key,
    this.title = 'Delete Scan?',
    this.message =
        'This will permanently delete the scan and all its pages. This cannot be undone.',
  });

  static Future<bool> show(
    BuildContext context, {
    String title = 'Delete Scan?',
    String? message,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteConfirmationDialog(
        title: title,
        message:
            message ??
            'This will permanently delete the scan and all its pages. This cannot be undone.',
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
