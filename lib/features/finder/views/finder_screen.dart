import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../data/finder_entry.dart';
import '../providers/finder_provider.dart';
import 'widgets/folder_grid_tile.dart';
import 'widgets/new_folder_dialog.dart';
import 'widgets/scan_grid_tile.dart';

class FinderScreen extends StatefulWidget {
  const FinderScreen({super.key});

  @override
  State<FinderScreen> createState() => _FinderScreenState();
}

class _FinderScreenState extends State<FinderScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<FinderProvider>();
      if (!p.initialised) p.refreshRoot();
    });
  }

  @override
  Widget build(BuildContext context) {
    final finder = context.watch<FinderProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.finder),
        actions: [
          IconButton(
            tooltip: AppStrings.newFolder,
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: () => NewFolderDialog.show(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: finder.refreshRoot,
        child: _Body(finder: finder),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.finder});
  final FinderProvider finder;

  @override
  Widget build(BuildContext context) {
    if (finder.loading && !finder.initialised) {
      return const Center(child: CircularProgressIndicator());
    }
    final entries = finder.rootEntries();
    if (entries.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 96),
          EmptyState(
            icon: Icons.folder_open_outlined,
            title: AppStrings.emptyFolder,
            action: TextButton.icon(
              onPressed: () => NewFolderDialog.show(context),
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text(AppStrings.newFolder),
            ),
          ),
        ],
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.78,
      ),
      itemCount: entries.length,
      itemBuilder: (_, i) {
        final entry = entries[i];
        return switch (entry) {
          FolderFinderEntry() => FolderGridTile(
              folder: entry.folder,
              onTap: () => context
                  .push(RoutePaths.finderFolderFor(entry.folder.folderId)),
            ),
          ScanFinderEntry() => ScanGridTile(
              scan: entry.scan,
              onTap: () => context.push(RoutePaths.scanViewerFor(entry.scan.scanId)),
            ),
        };
      },
    );
  }
}
