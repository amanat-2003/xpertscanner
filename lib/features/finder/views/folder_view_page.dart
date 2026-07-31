import 'package:lucide_icons/lucide_icons.dart';

import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/error/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/scan_actions.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/delete_confirmation_dialog.dart';
import '../../../core/widgets/rename_dialog.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../library/providers/search_provider.dart';
import '../../library/views/search_scans_view.dart';
import '../providers/finder_provider.dart';
import '../../library/views/widgets/scan_card.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.78,
);

/// Page that lists every scan inside a single custom folder. Mirrors the
/// Finder tab's gallery/list toggle and reuses the same scan tile widgets.
///
/// Routed via `/folder/{folderId}` — id-based so the URL survives renames.
class FolderViewPage extends StatefulWidget {
  final String folderId;

  const FolderViewPage({super.key, required this.folderId});

  @override
  State<FolderViewPage> createState() => _FolderViewPageState();
}

class _FolderViewPageState extends State<FolderViewPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FinderProvider>().loadScansForFolder(widget.folderId);
    });
  }

  Future<void> _renameFolder(BuildContext context, String currentName) async {
    final newName = await RenameDialog.show(
      context,
      currentName,
      title: 'Rename Folder',
      hint: 'Enter folder name',
    );
    if (newName == null || newName == currentName || !context.mounted) return;

    try {
      await context.read<FinderProvider>().renameFolder(widget.folderId, newName);
      // No pushReplacement: the URL is /folder/<folderId> which never changes
      // on rename, and the AppBar text rebuilds from FinderProvider.folders.
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _deleteFolder(BuildContext context, int scanCount) async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete Folder?',
      message: scanCount == 0
          ? 'Delete this empty folder? This cannot be undone.'
          : 'This folder contains $scanCount scan(s). They will be moved to the root before the folder is deleted.',
    );
    if (!confirmed || !context.mounted) return;

    try {
      await context.read<FinderProvider>().deleteFolder(
            widget.folderId,
            moveContentsToRoot: scanCount > 0,
          );
      if (context.mounted) {
        await context.read<LibraryProvider>().loadScans();
        if (context.mounted) {
          SnackbarUtils.showSuccess(context, 'Folder deleted.');
          context.pop();
        }
      }
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Scaffold(
      body: Consumer2<FinderProvider, LibraryProvider>(
        builder: (context, finder, library, _) {
          final folderName = finder.folderNameFor(widget.folderId);
          final scansInFolder = finder.getScans(widget.folderId);

          return SafeArea(
            top: false,
            child: CustomRefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  finder.loadFolders(),
                  finder.loadScansForFolder(widget.folderId),
                  library.loadScans(),
                ]);
              },
              builder: (ctx, scrollable, controller) {
                return AnimatedBuilder(
                  animation: controller,
                  builder: (_, c) {
                    final pull = controller.value.clamp(0.0, 1.0);
                    return Stack(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: pull * 60),
                          child: c,
                        ),
                        Positioned(
                          top: MediaQuery.of(ctx).padding.top + 60,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Opacity(
                              opacity: pull,
                              child: Transform.rotate(
                                angle: controller.value * 6.28,
                                child: Icon(
                                  LucideIcons.refreshCw,
                                  color: accentColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                  child: scrollable,
                );
              },
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    expandedHeight: 110,
                    leading: BackButton(
                      onPressed: () => context.pop(),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      titlePadding: const EdgeInsets.fromLTRB(56, 0, 0, 16),
                      title: Text(
                        folderName ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      background: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accentColor.withValues(alpha: 0.15),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    actions: [
                      IconButton(
                        icon: const Icon(LucideIcons.search),
                        onPressed: () {
                          context.read<SearchProvider>().clearFilters();
                          context.read<SearchProvider>().toggleFolderFilter(widget.folderId);
                          Navigator.of(context).push(
                            PageRouteBuilder(
                              pageBuilder: (context, animation, secondaryAnimation) => 
                                  const SearchScansView(),
                              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                return FadeTransition(opacity: animation, child: child);
                              },
                              transitionDuration: const Duration(milliseconds: 300),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: Icon(
                          finder.viewMode == FinderViewMode.gallery
                              ? LucideIcons.list
                              : LucideIcons.layoutGrid,
                        ),
                        onPressed: finder.toggleViewMode,
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(LucideIcons.moreVertical),
                        onSelected: (v) {
                          if (v == 'rename' && folderName != null) {
                            _renameFolder(context, folderName);
                          }
                          if (v == 'delete') {
                            _deleteFolder(context, scansInFolder.length);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename folder'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete folder'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (library.isLoading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (scansInFolder.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.folderOpen,
                              size: 64,
                              color: isDark
                                  ? AppColors.darkTextHint
                                  : AppColors.textHint,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No scans in this folder',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    finder.viewMode == FinderViewMode.gallery
                        ? _buildGallerySliver(context, scansInFolder)
                        : _buildListSliver(context, scansInFolder),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGallerySliver(
    BuildContext context,
    List<ScanModel> scansInFolder,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (_, i) {
            final scan = scansInFolder[i];
            return ScanCard(
              key: ValueKey(scan.id),
              scan: scan,
              displayMode: ScanCardDisplayMode.gallery,
              heroTagPrefix: 'folder_gallery_',
              onTap: () => ScanActions.openDetail(context, scan),
              onLongPress: () => ScanActions.showMoreSheet(context, scan),
            );
          },
          childCount: scansInFolder.length,
        ),
        gridDelegate: _kGridDelegate,
      ),
    );
  }

  Widget _buildListSliver(
    BuildContext context,
    List<ScanModel> scansInFolder,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      sliver: SliverList.builder(
        itemCount: scansInFolder.length,
        itemBuilder: (_, i) {
          final scan = scansInFolder[i];
          return ScanCard(
            key: ValueKey(scan.id),
            scan: scan,
            displayMode: ScanCardDisplayMode.list,
            heroTagPrefix: 'folder_list_',
            onTap: () => ScanActions.openDetail(context, scan),
            onLongPress: () => ScanActions.showMoreSheet(context, scan),
            onMore: () => ScanActions.showMoreSheet(context, scan),
          );
        },
      ),
    );
  }
}
