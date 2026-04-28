import 'package:flutter/material.dart';

/// Dialog to pick a target folder or create a new one.
/// Returns the selected folder name, or null to save at root.
class FolderPickerDialog extends StatefulWidget {
  final List<String> existingFolders;

  const FolderPickerDialog({super.key, required this.existingFolders});

  @override
  State<FolderPickerDialog> createState() => _FolderPickerDialogState();
}

class _FolderPickerDialogState extends State<FolderPickerDialog> {
  String? _selected;
  bool _isCreatingNew = false;
  final _newFolderController = TextEditingController();

  @override
  void dispose() {
    _newFolderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Choose Location'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Root option ──
            RadioListTile<String?>(
              title: const Text('Root (No folder)'),
              value: null,
              groupValue: _selected,
              onChanged: (v) => setState(() => _selected = v),
            ),

            // ── Existing folders ──
            ...widget.existingFolders.map(
              (folder) => RadioListTile<String?>(
                title: Text(folder),
                value: folder,
                groupValue: _selected,
                onChanged: (v) => setState(() => _selected = v),
              ),
            ),

            const Divider(),

            // ── Create new folder ──
            if (_isCreatingNew)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _newFolderController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'New folder name',
                    isDense: true,
                  ),
                ),
              )
            else
              TextButton.icon(
                onPressed: () => setState(() => _isCreatingNew = true),
                icon: const Icon(Icons.create_new_folder_outlined),
                label: const Text('Create New Folder'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (_isCreatingNew && _newFolderController.text.trim().isNotEmpty) {
              Navigator.pop(context, _newFolderController.text.trim());
            } else {
              Navigator.pop(context, _selected);
            }
          },
          child: const Text('Select'),
        ),
      ],
    );
  }
}
