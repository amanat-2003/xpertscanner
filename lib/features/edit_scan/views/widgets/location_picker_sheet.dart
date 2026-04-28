import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/name_sanitizer.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../finder/data/folder_model.dart';
import '../../../finder/providers/finder_provider.dart';

/// Bottom sheet that lets the user pick a destination folder. The Home
/// (`null`) option means "save at file_system/ root". `New folder` is also
/// offered inline since this is the only chance the user has to organise.
class LocationPickerSheet extends StatelessWidget {
  const LocationPickerSheet({
    super.key,
    required this.selectedFolder,
    required this.onSelected,
  });

  final Folder? selectedFolder;
  final ValueChanged<Folder?> onSelected;

  static Future<void> show(
    BuildContext context, {
    required Folder? selectedFolder,
    required ValueChanged<Folder?> onSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => LocationPickerSheet(
        selectedFolder: selectedFolder,
        onSelected: onSelected,
      ),
    );
  }

  Future<void> _createFolder(BuildContext context) async {
    final controller = TextEditingController();
    String? error;
    final created = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(builder: (ctx, setState) {
          return AlertDialog(
            title: const Text(AppStrings.newFolder),
            content: TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: AppStrings.folderName,
                errorText: error,
              ),
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: const Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () async {
                  final value = controller.text.trim();
                  final invalid = NameSanitizer.validateFolderName(value);
                  if (invalid != null) {
                    setState(() => error = invalid);
                    return;
                  }
                  final folder =
                      await ctx.read<FinderProvider>().createFolder(value);
                  if (!ctx.mounted) return;
                  if (folder != null) {
                    onSelected(folder);
                    Navigator.of(dialogCtx).pop(true);
                  } else {
                    setState(() => error = AppStrings.duplicateFolderName);
                  }
                },
                child: const Text(AppStrings.save),
              ),
            ],
          );
        });
      },
    );
    if (created == true && context.mounted) {
      AppSnackbar.showInfo('Folder created.');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final finder = context.watch<FinderProvider>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(AppStrings.chooseDestination,
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text(AppStrings.rootFolderLabel),
              trailing: selectedFolder == null
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                onSelected(null);
                Navigator.of(context).pop();
              },
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: finder.folders.length,
                itemBuilder: (_, i) {
                  final f = finder.folders[i];
                  final selected = f.folderId == selectedFolder?.folderId;
                  return ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(f.displayName),
                    trailing: selected ? const Icon(Icons.check) : null,
                    onTap: () {
                      onSelected(f);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text(AppStrings.newFolder),
              onTap: () => _createFolder(context),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}
