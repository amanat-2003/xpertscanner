import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';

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
import '../../../core/widgets/scan_thumbnail.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../shell/providers/navigation_provider.dart';
import '../providers/finder_provider.dart';
import 'widgets/create_folder_dialog.dart';
import 'widgets/folder_tile.dart';
import 'widgets/scan_tile_gallery.dart';
import 'widgets/scan_tile_list.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.78,
);

/// Finder tab — browse applicationDocumentsDirectory/file_system/.
///
/// Supports gallery + list view modes (persisted), folder click-through,
/// scan→folder drag-and-drop, real scan names (looked up via [LibraryProvider]),
/// scan tap → detail page, scan long-press → unified action sheet.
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
      // Library scans drive scanName lookup — make sure they're loaded.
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

  /// Look up a [ScanModel] by the on-disk directory of a scan tile.
  ScanModel? _scanForDir(Directory dir, List<ScanModel> scans) {
    final uuid = dir.path.split('/').last;
    for (final s in scans) {
      if (s.id == uuid) return s;
      // Fallback: match by scan_path tail in case ids drift.
      if (s.scanPath.endsWith('/$uuid')) return s;
    }
    return null;
  }

  Future<void> _moveScanToFolder(ScanModel scan, String folderName) async {
    try {
      await context.read<LibraryProvider>().moveScan(scan, folderName);
      if (mounted) {
        await context.read<FinderProvider>().loadFileSystem();
      }
      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          'Moved "${scan.scanName}" into $folderName.',
        );
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Folder management ──

  void _showFolderManagement(String folderName) {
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
                    folderName,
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
                    await _renameFolder(folderName);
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
                    _confirmDeleteFolder(folderName);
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

  Future<void> _renameFolder(String oldName) async {
    final newName = await RenameDialog.show(
      context,
      oldName,
      title: 'Rename Folder',
      hint: 'Enter new folder name',
      confirmLabel: 'Rename',
    );
    if (newName == null || newName == oldName || !mounted) return;
    try {
      await context.read<FinderProvider>().renameFolder(oldName, newName);
      if (mounted) SnackbarUtils.showSuccess(context, 'Folder renamed.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  void _confirmDeleteFolder(String folderName) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete "$folderName"?'),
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
              await _deleteFolder(folderName, moveToRoot: false);
            },
            child: const Text(
              'Delete scans',
              style: TextStyle(color: AppColors.error),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteFolder(folderName, moveToRoot: true);
            },
            child: const Text('Keep scans'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteFolder(String name, {required bool moveToRoot}) async {
    try {
      await context
          .read<FinderProvider>()
          .deleteFolder(name, moveContentsToRoot: moveToRoot);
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
        final isEmpty = finder.folders.isEmpty && finder.scanDirs.isEmpty;
        final isShimmer = finder.isLoading && isEmpty;

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            context.read<NavigationProvider>().onScroll(n);
            return false;
          },
          child: CustomRefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                finder.loadFileSystem(),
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
                  _buildContentSliver(finder, library),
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
          icon: const Icon(LucideIcons.refreshCw),
          onPressed: finder.loadFileSystem,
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

  Widget _buildContentSliver(FinderProvider finder, LibraryProvider library) {
    return finder.viewMode == FinderViewMode.gallery
        ? _buildGallerySliver(finder, library.scans)
        : _buildListSliver(finder, library.scans);
  }

  Widget _buildGallerySliver(FinderProvider finder, List<ScanModel> scans) {
    final folders = finder.folders;
    final scanDirs = finder.scanDirs;

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (_, index) {
            if (index < folders.length) {
              final name = folders[index].path.split('/').last;
              return FolderTile(
                folderName: name,
                onTap: () => context.push('${RoutePaths.folderView}/$name'),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  _showFolderManagement(name);
                },
                onScanDropped: (scan) => _moveScanToFolder(scan, name),
              );
            }
            final dir = scanDirs[index - folders.length];
            final scan = _scanForDir(dir, scans);
            if (scan == null) return const SizedBox.shrink();

            return LongPressDraggable<ScanModel>(
              data: scan,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: SizedBox(
                width: 100,
                height: 130,
                child: Material(
                  color: Colors.transparent,
                  child: ScanThumbnail(scan: scan, fit: BoxFit.cover),
                ),
              ),
              childWhenDragging: const Opacity(
                opacity: 0.3,
                child: SizedBox.shrink(),
              ),
              child: ScanTileGallery(
                scan: scan,
                onTap: () => ScanActions.openDetail(context, scan),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  ScanActions.showMoreSheet(context, scan);
                },
              ),
            );
          },
          childCount: folders.length + scanDirs.length,
        ),
        gridDelegate: _kGridDelegate,
      ),
    );
  }

  Widget _buildListSliver(FinderProvider finder, List<ScanModel> scans) {
    final folders = finder.folders;
    final scanDirs = finder.scanDirs;

    return SliverPadding(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      sliver: SliverList.builder(
        itemCount: folders.length + scanDirs.length,
        itemBuilder: (_, index) {
          if (index < folders.length) {
            final name = folders[index].path.split('/').last;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: _FolderListDragTarget(
                folderName: name,
                onTap: () => context.push('${RoutePaths.folderView}/$name'),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  _showFolderManagement(name);
                },
                onScanDropped: (scan) => _moveScanToFolder(scan, name),
              ),
            );
          }

          final dir = scanDirs[index - folders.length];
          final scan = _scanForDir(dir, scans);
          if (scan == null) return const SizedBox.shrink();

          return LongPressDraggable<ScanModel>(
            data: scan,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: SizedBox(
              width: 220,
              child: Material(
                color: Colors.transparent,
                child: ScanTileList(
                  scan: scan,
                  onTap: () {},
                ),
              ),
            ),
            child: ScanTileList(
              scan: scan,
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
  final String folderName;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final void Function(ScanModel scan) onScanDropped;

  const _FolderListDragTarget({
    required this.folderName,
    required this.onTap,
    required this.onScanDropped,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<ScanModel>(
      onWillAcceptWithDetails: (details) =>
          details.data.folderName != folderName,
      onAcceptWithDetails: (details) => onScanDropped(details.data),
      builder: (context, candidates, _) {
        return _FolderListRow(
          folderName: folderName,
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
