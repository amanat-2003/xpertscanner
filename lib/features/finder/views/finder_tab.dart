import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../providers/finder_provider.dart';
import 'widgets/create_folder_dialog.dart';
import 'widgets/folder_tile.dart';
import 'widgets/scan_tile.dart';

/// Finder tab — browse applicationDocumentsDirectory/file_system/.
/// Shows folders and scan directories in a grid.
class FinderTab extends StatefulWidget {
  const FinderTab({super.key});

  @override
  State<FinderTab> createState() => _FinderTabState();
}

class _FinderTabState extends State<FinderTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FinderProvider>().loadFileSystem();
    });
  }

  Future<void> _createFolder() async {
    final name = await CreateFolderDialog.show(context);
    if (name == null || !mounted) return;

    try {
      await context.read<FinderProvider>().createFolder(name);
      if (mounted) SnackbarUtils.showSuccess(context, 'Folder created.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FinderProvider>(
      builder: (_, finder, __) {
        if (finder.isLoading &&
            finder.folders.isEmpty &&
            finder.scanDirs.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final isEmpty = finder.folders.isEmpty && finder.scanDirs.isEmpty;

        return Column(
          children: [
            // ── Header bar ──
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(
                children: [
                  Text(
                    'My Files',
                    style: context.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.create_new_folder_outlined),
                    onPressed: _createFolder,
                    tooltip: 'New Folder',
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () => finder.loadFileSystem(),
                    tooltip: 'Refresh',
                  ),
                ],
              ),
            ),

            if (isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.folder_open_outlined,
                        size: 64,
                        color: AppColors.textHint,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No files yet',
                        style: context.textTheme.titleMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your saved scans and folders will appear here',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: AppColors.textHint,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: RefreshIndicator(
                  onRefresh: finder.loadFileSystem,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.9,
                        ),
                    itemCount: finder.folders.length + finder.scanDirs.length,
                    itemBuilder: (_, index) {
                      // Folders first, then scan directories.
                      if (index < finder.folders.length) {
                        final folder = finder.folders[index];
                        final name = folder.path.split('/').last;
                        return FolderTile(
                          folderName: name,
                          onTap: () {
                            // TODO: Navigate into folder to show its scans.
                          },
                        );
                      }

                      final scanDir =
                          finder.scanDirs[index - finder.folders.length];
                      final uuid = scanDir.path.split('/').last;
                      return ScanTile(
                        scanUuid: uuid,
                        onTap: () {
                          // TODO: Open scan detail / viewer.
                        },
                      );
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
