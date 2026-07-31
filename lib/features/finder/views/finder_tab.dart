import 'package:lucide_icons/lucide_icons.dart';

import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/scan_actions.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/drag_handle.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/rename_dialog.dart';
import '../../../core/widgets/scan_thumbnail_v2.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../shell/providers/navigation_provider.dart';
import '../models/folder_model.dart';
import '../providers/finder_provider.dart';
import 'widgets/create_folder_dialog.dart';
import 'widgets/folder_tile.dart';
import '../../library/views/widgets/scan_card.dart';
import '../../library/views/search_scans_view.dart';
import '../../library/providers/search_provider.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.78,
);

/// Finder tab — browses folders + root scans, both sourced from Supabase.
///
/// Supports gallery + list view modes (persisted), folder click-through,
/// scan→folder drag-and-drop, scan tap → detail, scan long-press → action sheet.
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
      context.read<FinderProvider>().loadFolders();
      context.read<FinderProvider>().loadScansForFolder(null);
      context.read<LibraryProvider>().loadScans();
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

  Future<void> _moveScanToFolder(ScanModel scan, FolderModel folder) async {
    try {
      await ScanActions.performMove(context, scan, folder.id);
      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          'Moved "${scan.scanName}" into ${folder.folderName}.',
        );
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Folder management ──

  void _showFolderManagement(FolderModel folder) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

        return GlassContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const DragHandle(),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                  child: Text(
                    folder.folderName,
                    style: Theme.of(sheetCtx).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ListTile(
                  leading: Icon(LucideIcons.pencil, color: accentColor),
                  title: const Text('Rename folder'),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    await _renameFolder(folder);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    LucideIcons.trash2,
                    color: AppColors.error,
                  ),
                  title: const Text(
                    'Delete folder',
                    style: TextStyle(color: AppColors.error),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _confirmDeleteFolder(folder);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _renameFolder(FolderModel folder) async {
    final newName = await RenameDialog.show(
      context,
      folder.folderName,
      title: 'Rename Folder',
      hint: 'Enter new folder name',
      confirmLabel: 'Rename',
    );
    if (newName == null || newName == folder.folderName || !mounted) return;
    try {
      await context.read<FinderProvider>().renameFolder(folder.id, newName);
      if (mounted) SnackbarUtils.showSuccess(context, 'Folder renamed.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  void _confirmDeleteFolder(FolderModel folder) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete "${folder.folderName}"?'),
        content: const Text(
          'What should happen to the scans inside this folder?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteFolder(folder, moveToRoot: false);
            },
            child: const Text(
              'Delete scans',
              style: TextStyle(color: AppColors.error),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteFolder(folder, moveToRoot: true);
            },
            child: const Text('Keep scans'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteFolder(
    FolderModel folder, {
    required bool moveToRoot,
  }) async {
    try {
      await context
          .read<FinderProvider>()
          .deleteFolder(folder.id, moveContentsToRoot: moveToRoot);
      // The FK is ON DELETE SET NULL — when keeping scans, Postgres
      // re-parents them to root behind our back, so the in-memory library
      // list needs a reload. When deleting scans, the rows are gone, so
      // also reload to drop them from the cached list.
      if (mounted) {
        await context.read<LibraryProvider>().loadScans();
      }
      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          moveToRoot
              ? 'Folder deleted. Scans moved to root.'
              : 'Folder and all scans deleted.',
        );
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Consumer2<FinderProvider, LibraryProvider>(
      builder: (context, finder, library, child) {
        final rootScans = finder.getScans(null);
        final folders = finder.folders;
        final isEmpty = folders.isEmpty && rootScans.isEmpty;
        final isShimmer =
            (finder.isLoading || library.isLoading) && isEmpty;

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            context.read<NavigationProvider>().onScroll(n);
            return false;
          },
          child: CustomRefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                finder.loadFolders(),
                finder.loadScansForFolder(null),
                library.loadScans(),
              ]);
            },
            builder: (ctx, scrollable, controller) {
              return AnimatedBuilder(
                animation: controller,
                builder: (_, c) {
                  final pullFraction = controller.value.clamp(0.0, 1.0);
                  return Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: pullFraction * 60),
                        child: c,
                      ),
                      Positioned(
                        top: MediaQuery.of(ctx).padding.top + 8,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Opacity(
                            opacity: pullFraction,
                            child: Transform.rotate(
                              angle: controller.value * 3.14159 * 2,
                              child: Icon(
                                LucideIcons.refreshCw,
                                color: accentColor,
                                size: 24,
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
                _buildAppBar(context, finder, accentColor),
                if (isShimmer)
                  _buildShimmerSliver()
                else if (isEmpty)
                  _buildEmptySliver(context, isDark)
                else
                  _buildContentSliver(finder, folders, rootScans),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Slivers ──

  SliverAppBar _buildAppBar(
    BuildContext context,
    FinderProvider finder,
    Color accentColor,
  ) {
    return SliverAppBar(
      pinned: true,
      floating: true,
      expandedHeight: 110,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 0, 16),
        title: const Text('My Files'),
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
          icon: Icon(
            finder.viewMode == FinderViewMode.gallery
                ? LucideIcons.list
                : LucideIcons.layoutGrid,
          ),
          onPressed: finder.toggleViewMode,
          tooltip: finder.viewMode == FinderViewMode.gallery
              ? 'List view'
              : 'Gallery view',
        ),
        IconButton(
          icon: const Icon(LucideIcons.folderPlus),
          onPressed: _createFolder,
          tooltip: 'New Folder',
        ),
        IconButton(
          icon: const Icon(LucideIcons.search),
          onPressed: () {
            context.read<SearchProvider>().clearFilters();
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
          tooltip: 'Search',
        ),
        IconButton(
          icon: const Icon(LucideIcons.refreshCw),
          onPressed: finder.loadFolders,
          tooltip: 'Refresh',
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12, left: 4),
          child: UserAvatar(
            radius: 16,
            onTap: () => context.push(RoutePaths.settings),
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerSliver() {
    return SliverPadding(
      padding: const EdgeInsets.all(12),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (context, index) => ShimmerBox(
            height: double.infinity,
            borderRadius: BorderRadius.circular(12),
          ),
          childCount: 6,
        ),
        gridDelegate: _kGridDelegate,
      ),
    );
  }

  Widget _buildEmptySliver(BuildContext context, bool isDark) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Lottie.asset(
              'assets/lottie/empty_finder.json',
              width: MediaQuery.of(context).size.width * 0.5,
              repeat: true,
              errorBuilder: (context, error, stackTrace) => Icon(
                LucideIcons.folderOpen,
                size: 80,
                color: isDark ? AppColors.darkTextHint : AppColors.textHint,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No files yet',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Your saved scans and folders will appear here',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentSliver(
    FinderProvider finder,
    List<FolderModel> folders,
    List<ScanModel> rootScans,
  ) {
    return finder.viewMode == FinderViewMode.gallery
        ? _buildGallerySliver(folders, rootScans)
        : _buildListSliver(folders, rootScans);
  }

  Widget _buildGallerySliver(
    List<FolderModel> folders,
    List<ScanModel> rootScans,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (_, index) {
            if (index < folders.length) {
              final folder = folders[index];
              return FolderTile(
                key: ValueKey(folder.id),
                folder: folder,
                onTap: () => context.push('${RoutePaths.folderView}/${folder.id}'),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  _showFolderManagement(folder);
                },
                onScanDropped: (scan) => _moveScanToFolder(scan, folder),
              );
            }
            final scan = rootScans[index - folders.length];

            return LongPressDraggable<ScanModel>(
              data: scan,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: SizedBox(
                width: 100,
                height: 130,
                child: Material(
                  color: Colors.transparent,
                  child: ScanThumbnailV2(scan: scan, fit: BoxFit.cover),
                ),
              ),
              childWhenDragging: const Opacity(
                opacity: 0.3,
                child: SizedBox.shrink(),
              ),
              child: ScanCard(
                key: ValueKey(scan.id),
                scan: scan,
                displayMode: ScanCardDisplayMode.gallery,
                heroTagPrefix: 'finder_gallery_',
                onTap: () => ScanActions.openDetail(context, scan),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  ScanActions.showMoreSheet(context, scan);
                },
              ),
            );
          },
          childCount: folders.length + rootScans.length,
        ),
        gridDelegate: _kGridDelegate,
      ),
    );
  }

  Widget _buildListSliver(
    List<FolderModel> folders,
    List<ScanModel> rootScans,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      sliver: SliverList.builder(
        itemCount: folders.length + rootScans.length,
        itemBuilder: (_, index) {
          if (index < folders.length) {
            final folder = folders[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: _FolderListDragTarget(
                key: ValueKey(folder.id),
                folder: folder,
                onTap: () => context.push('${RoutePaths.folderView}/${folder.id}'),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  _showFolderManagement(folder);
                },
                onScanDropped: (scan) => _moveScanToFolder(scan, folder),
              ),
            );
          }

          final scan = rootScans[index - folders.length];

          return LongPressDraggable<ScanModel>(
            data: scan,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: SizedBox(
              width: 220,
              child: Material(
                color: Colors.transparent,
                child: ScanCard(
                  key: ValueKey(scan.id),
                  scan: scan,
                  displayMode: ScanCardDisplayMode.list,
                  heroTagPrefix: 'finder_list_drag_',
                  onTap: () {},
                ),
              ),
            ),
            child: ScanCard(
              key: ValueKey(scan.id),
              scan: scan,
              displayMode: ScanCardDisplayMode.list,
              heroTagPrefix: 'finder_list_',
              onTap: () => ScanActions.openDetail(context, scan),
              onLongPress: () {
                HapticFeedback.mediumImpact();
                ScanActions.showMoreSheet(context, scan);
              },
              onMore: () => ScanActions.showMoreSheet(context, scan),
            ),
          );
        },
      ),
    );
  }
}

// ── Horizontal folder row with DragTarget support (list view only) ──

class _FolderListDragTarget extends StatelessWidget {
  final FolderModel folder;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final void Function(ScanModel scan) onScanDropped;

  const _FolderListDragTarget({
    super.key,
    required this.folder,
    required this.onTap,
    required this.onScanDropped,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<ScanModel>(
      onWillAcceptWithDetails: (details) =>
          details.data.folderId != folder.id,
      onAcceptWithDetails: (details) => onScanDropped(details.data),
      builder: (context, candidates, _) {
        return _FolderListRow(
          folderName: folder.folderName,
          highlight: candidates.isNotEmpty,
          onTap: onTap,
          onLongPress: onLongPress,
        );
      },
    );
  }
}

class _FolderListRow extends StatelessWidget {
  final String folderName;
  final bool highlight;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _FolderListRow({
    required this.folderName,
    required this.highlight,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final borderColor = highlight
        ? accentColor
        : (isDark ? AppColors.darkDivider : AppColors.divider);

    return BouncyTap(
      onTap: onTap,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: highlight
                ? accentColor.withValues(alpha: 0.08)
                : (isDark ? AppColors.darkCard : AppColors.surface),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: highlight ? 2 : 1),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.folder, size: 32, color: accentColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  folderName,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: isDark ? AppColors.darkTextHint : AppColors.textHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
