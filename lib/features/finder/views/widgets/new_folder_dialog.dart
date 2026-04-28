import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/name_sanitizer.dart';
import '../../providers/finder_provider.dart';

/// Root-only "New folder" dialog. Validates against illegal characters
/// before submit so we never round-trip a doomed insert.
class NewFolderDialog extends StatefulWidget {
  const NewFolderDialog({super.key});

  static Future<void> show(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => const NewFolderDialog());

  @override
  State<NewFolderDialog> createState() => _NewFolderDialogState();
}

class _NewFolderDialogState extends State<NewFolderDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _controller.text.trim();
    final invalid = NameSanitizer.validateFolderName(value);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() => _busy = true);
    final folder = await context.read<FinderProvider>().createFolder(value);
    if (!mounted) return;
    setState(() => _busy = false);
    if (folder != null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = AppStrings.duplicateFolderName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.newFolder),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: AppStrings.folderName,
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(AppStrings.save),
        ),
      ],
    );
  }
}
