import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'bouncy_tap.dart';
import 'drag_handle.dart';
import 'glass_container.dart';

/// Bottom sheet to rename a scan or folder. Returns the entered name (trimmed)
/// or null if cancelled.
class RenameDialog {
  RenameDialog._();

  static Future<String?> show(
    BuildContext context,
    String currentName, {
    String title = 'Rename Scan',
    String hint = 'Enter new name',
    String confirmLabel = 'Rename',
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RenameSheet(
        currentName: currentName,
        title: title,
        hint: hint,
        confirmLabel: confirmLabel,
      ),
    );
  }
}

class _RenameSheet extends StatefulWidget {
  final String currentName;
  final String title;
  final String hint;
  final String confirmLabel;

  const _RenameSheet({
    required this.currentName,
    required this.title,
    required this.hint,
    required this.confirmLabel,
  });

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.currentName.length,
      );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DragHandle(),
            const SizedBox(height: 8),
            Text(
              widget.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: TextStyle(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.textPrimary,
              ),
              decoration: InputDecoration(hintText: widget.hint),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: BouncyTap(
                    onTap: () => Navigator.of(context).pop(),
                    child: OutlinedButton(
                      onPressed: null,
                      child: const Text('Cancel'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BouncyTap(
                    onTap: _submit,
                    child: ElevatedButton(
                      onPressed: null,
                      child: Text(widget.confirmLabel),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
