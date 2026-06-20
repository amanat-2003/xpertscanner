import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'bouncy_tap_button.dart';
import 'drag_handle.dart';
import 'glass_container.dart';

/// Bottom sheet to set or remove a password. Returns the entered password
/// or empty string to remove. Null if cancelled.
class PasswordDialog {
  PasswordDialog._();

  static Future<String?> show(
    BuildContext context, {
    bool hasExisting = false,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PasswordSheet(
        hasExisting: hasExisting,
      ),
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  final bool hasExisting;

  const _PasswordSheet({required this.hasExisting});

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final pass = _controller.text;
    Navigator.of(context).pop(pass);
  }

  void _remove() {
    Navigator.of(context).pop('');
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
            Text(widget.hasExisting ? 'Update Password' : 'Set Password', 
              style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              autofocus: true,
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: TextStyle(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.textPrimary,
              ),
              decoration: const InputDecoration(hintText: 'Enter password for PDF'),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.hasExisting) ...[
                  Expanded(
                    child: BouncyTapButton(
                      variant: ButtonVariant.danger,
                      onPressed: _remove,
                      child: const Text('Remove'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ] else ...[
                  Expanded(
                    child: BouncyTapButton(
                      variant: ButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: BouncyTapButton(
                    variant: ButtonVariant.primary,
                    onPressed: _submit,
                    child: const Text('Save'),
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
