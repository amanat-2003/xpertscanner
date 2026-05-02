import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/drag_handle.dart';
import '../../../../core/widgets/glass_container.dart';

/// Bottom sheet to pick a target folder or create a new one.
/// Returns the selected folder name, or null for root.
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

  void _submit() {
    if (_isCreatingNew && _newFolderController.text.trim().isNotEmpty) {
      Navigator.of(context).pop(_newFolderController.text.trim());
    } else {
      Navigator.of(context).pop(_selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return GlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollController) {
          return Column(
            children: [
              const DragHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Choose Location',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    // Root option
                    _FolderOption(
                      title: 'Root (No folder)',
                      selected: _selected == null && !_isCreatingNew,
                      accentColor: accentColor,
                      onTap: () => setState(() {
                        _selected = null;
                        _isCreatingNew = false;
                      }),
                    ),
                    // Existing folders
                    ...widget.existingFolders.map(
                      (folder) => _FolderOption(
                        title: folder,
                        selected: _selected == folder,
                        accentColor: accentColor,
                        onTap: () => setState(() {
                          _selected = folder;
                          _isCreatingNew = false;
                        }),
                      ),
                    ),
                    const Divider(height: 16),
                    // Create new folder
                    if (_isCreatingNew)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TextField(
                          controller: _newFolderController,
                          autofocus: true,
                          decoration: const InputDecoration(
                            hintText: 'New folder name',
                          ),
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      )
                    else
                      ListTile(
                        leading: Icon(
                          Icons.create_new_folder_outlined,
                          color: accentColor,
                        ),
                        title: Text(
                          'Create New Folder',
                          style: TextStyle(color: accentColor),
                        ),
                        onTap: () => setState(() => _isCreatingNew = true),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  12,
                  24,
                  MediaQuery.viewInsetsOf(context).bottom + 24,
                ),
                child: Row(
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
                          child: const Text('Select'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FolderOption extends StatelessWidget {
  final String title;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  const _FolderOption({
    required this.title,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: selected ? accentColor : null,
        size: 22,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? accentColor : null,
        ),
      ),
    );
  }
}
