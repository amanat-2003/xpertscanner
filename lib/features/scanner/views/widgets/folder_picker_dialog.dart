import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap_button.dart';
import '../../../../core/widgets/drag_handle.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../finder/providers/finder_provider.dart';
import '../../../../core/utils/snackbar_utils.dart';

/// Bottom sheet to pick a target folder or create a new one.
/// Returns the selected folder name, or null for root.
class FolderPickerDialog extends StatefulWidget {
  const FolderPickerDialog({super.key});

  @override
  State<FolderPickerDialog> createState() => _FolderPickerDialogState();
}

class _FolderPickerDialogState extends State<FolderPickerDialog> {
  String? _selected;
  bool _isCreatingNew = false;
  bool _isSubmitting = false;
  final _newFolderController = TextEditingController();

  @override
  void dispose() {
    _newFolderController.dispose();
    super.dispose();
  }

  Future<void> _submitNewFolder() async {
    final name = _newFolderController.text.trim();
    if (name.isEmpty) return;

    setState(() => _isSubmitting = true);
    try {
      final finder = context.read<FinderProvider>();
      await finder.createFolder(name);
      await finder.loadFolders(); // Refresh local State

      if (mounted) {
        setState(() {
          _isCreatingNew = false;
          _selected = name;
          _newFolderController.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, 'Failed to create folder: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _submit() {
    Navigator.of(context).pop(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final finder = context.watch<FinderProvider>();
    final folderNames = finder.folderNames;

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
                    ...folderNames.map(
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
                        child: Row(
                          children: [
                            Expanded(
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
                                onSubmitted: (_) => _submitNewFolder(),
                              ),
                            ),
                            if (_isSubmitting)
                              const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                icon: Icon(
                                  LucideIcons.check,
                                  color: accentColor,
                                ),
                                onPressed: _submitNewFolder,
                              ),
                          ],
                        ),
                      )
                    else
                      ListTile(
                        leading: Icon(
                          LucideIcons.folderPlus,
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
                  MediaQuery.viewInsetsOf(context).bottom + 36,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: BouncyTapButton(
                        variant: ButtonVariant.secondary,
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: BouncyTapButton(
                        variant: ButtonVariant.primary,
                        onPressed: _submit,
                        child: const Text('Select'),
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
        selected ? LucideIcons.circleDot : LucideIcons.circle,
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
