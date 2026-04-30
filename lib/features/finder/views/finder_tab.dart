import 'dart:io';
import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/models/scan_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/scan_actions/delete_confirmation_dialog.dart';
import '../../../core/widgets/scan_actions/folder_more_bottom_sheet.dart';
import '../../../core/widgets/scan_actions/rename_dialog.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/providers/auth_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../shell/providers/navigation_provider.dart';
import '../providers/finder_provider.dart';
import 'widgets/create_folder_dialog.dart';
import 'widgets/folder_tile.dart';
import 'widgets/scan_tile.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.85,
);

/// Finder tab — browse applicationDocumentsDirectory/file_system/.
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
      context.read<FinderProvider>().loadFolders();
      // Ensure ScanModels are available for tile name + thumbnail
      // resolution even if the user opens Finder before Library.
      final lib = context.read<LibraryProvider>();
      if (lib.scans.isEmpty) lib.loadScans();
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

  Future<void> _deleteFolder(String name) async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete folder?',
      message:
          'The folder must be empty before it can be deleted. Move or delete its scans first.',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<FinderProvider>().deleteFolder(name);
      if (mounted) SnackbarUtils.showSuccess(context, 'Folder deleted.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _renameFolder(String oldName) async {
    final newName = await RenameDialog.show(context, oldName);
    if (newName == null || newName == oldName || !mounted) return;
    // Folder rename isn't yet supported by FinderRepository — surface a
    // friendly snackbar so the action stays discoverable. (Wiring the
    // repository call is a follow-up; not in current scope.)
    SnackbarUtils.showError(context, 'Folder rename is coming soon.');
  }

  void _openFolder(String name) {
    HapticFeedback.lightImpact();
    context.push('${RoutePaths.folderView}/$name');
  }

  void _openScan(ScanModel scan) {
    HapticFeedback.lightImpact();
    context.push(RoutePaths.scanDetail, extra: scan);
  }

  /// Resolve the scan's [ScanModel] from [LibraryProvider] using the
  /// directory's UUID (== `ScanModel.id`).
  ScanModel? _resolveScan(String uuid, LibraryProvider library) {
    for (final s in library.scans) {
      if (s.id == uuid) return s;
    }
    return null;
  }

  Future<void> _onScanDroppedOnFolder(ScanModel scan, String folderName) async {
    if (scan.folderName == folderName) return;
    HapticFeedback.lightImpact();
    try {
      await context.read<LibraryProvider>().moveScan(scan, folderName);
      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          'Moved “${scan.scanName}” to $folderName.',
        );
        await context.read<FinderProvider>().loadFileSystem();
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
      builder: (context, finder, library, _) {
        final isEmpty = finder.folders.isEmpty && finder.scanDirs.isEmpty;
        final isShimmer = finder.isLoading && isEmpty;
        final isList = finder.viewMode == FinderViewMode.list;

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            context.read<NavigationProvider>().onScroll(n);
            return false;
          },
          child: CustomRefreshIndicator(
            onRefresh: () async {
              await Future.wait([finder.loadFileSystem(), library.loadScans()]);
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
                                Icons.refresh_rounded,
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
                SliverAppBar(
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
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Center(
                        child: Consumer<AuthProvider>(
                          builder: (_, auth, __) => UserAvatar(
                            user: auth.user,
                            size: 32,
                            onTap: () => context.push(RoutePaths.settings),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        isList
                            ? Icons.grid_view_rounded
                            : Icons.view_list_rounded,
                      ),
                      tooltip: isList ? 'Grid view' : 'List view',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        finder.toggleViewMode();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.create_new_folder_outlined),
                      onPressed: _createFolder,
                      tooltip: 'New Folder',
                    ),
                  ],
                ),
                if (isShimmer)
                  SliverPadding(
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
                  )
                else if (isEmpty)
                  SliverFillRemaining(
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
                              Icons.folder_open_outlined,
                              size: 80,
                              color: isDark
                                  ? AppColors.darkTextHint
                                  : AppColors.textHint,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No files yet',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your saved scans and folders will appear here',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
                    sliver: isList
                        ? _buildListSliver(finder, library)
                        : _buildGridSliver(finder, library),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _draggableScan(ScanModel scan, Widget child) {
    // Drag-drop is enabled in the Finder ROOT only. The folder view
    // intentionally omits it (move-only via long-press menu).
    return LongPressDraggable<ScanModel>(
      data: scan,
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(
          opacity: 0.85,
          child: SizedBox(width: 110, height: 110, child: child),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: child),
      child: child,
    );
  }

  Widget _folderDragTarget({
    required String folderName,
    required Widget child,
  }) {
    return DragTarget<ScanModel>(
      onWillAcceptWithDetails: (d) => d.data.folderName != folderName,
      onAcceptWithDetails: (d) => _onScanDroppedOnFolder(d.data, folderName),
      builder: (_, candidate, __) {
        // candidate.isNotEmpty triggers the highlight on the FolderTile.
        return _withHighlight(child, candidate.isNotEmpty);
      },
    );
  }

  /// Wraps a [FolderTile] (or its outer container) and forwards a
  /// highlight flag by replacing the underlying tile.
  Widget _withHighlight(Widget child, bool highlighted) {
    if (child is FolderTile) {
      return FolderTile(
        folderName: child.folderName,
        onTap: child.onTap,
        onLongPress: child.onLongPress,
        isHighlighted: highlighted,
        isGrid: child.isGrid,
      );
    }
    return child;
  }

  SliverGrid _buildGridSliver(FinderProvider finder, LibraryProvider library) {
    return SliverGrid(
      gridDelegate: _kGridDelegate,
      delegate: SliverChildBuilderDelegate(
        (_, index) => _buildItem(index, finder, library, isGrid: true),
        childCount: finder.folders.length + finder.scanDirs.length,
      ),
    );
  }

  SliverList _buildListSliver(FinderProvider finder, LibraryProvider library) {
    return SliverList.separated(
      itemCount: finder.folders.length + finder.scanDirs.length,
      itemBuilder: (_, index) =>
          _buildItem(index, finder, library, isGrid: false),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
    );
  }

  Widget _buildItem(
    int index,
    FinderProvider finder,
    LibraryProvider library, {
    required bool isGrid,
  }) {
    if (index < finder.folders.length) {
      final folder = finder.folders[index];
      final name = folder.path
          .split(Platform.pathSeparator)
          .last
          .split('/')
          .last; // robust on Win + Posix paths
      final tile = FolderTile(
        folderName: name,
        onTap: () => _openFolder(name),
        onLongPress: () => FolderMoreBottomSheet.show(
          context,
          onRename: () => _renameFolder(name),
          onDelete: () => _deleteFolder(name),
        ),
        isGrid: isGrid,
      );
      return _folderDragTarget(folderName: name, child: tile);
    }

    final scanDir = finder.scanDirs[index - finder.folders.length];
    final uuid = scanDir.path
        .split(Platform.pathSeparator)
        .last
        .split('/')
        .last;
    final scan = _resolveScan(uuid, library);
    final tile = ScanTile(
      scan: scan,
      fallbackLabel: uuid,
      onTap: scan != null ? () => _openScan(scan) : () {},
      isGrid: isGrid,
    );
    if (scan == null) return tile;
    return _draggableScan(scan, tile);
  }
}
