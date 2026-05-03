import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';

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
import '../providers/finder_provider.dart';
import 'widgets/scan_tile_gallery.dart';
import 'widgets/scan_tile_list.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.78,
);

/// Page that lists every scan inside a single custom folder. Mirrors the
/// Finder tab's gallery/list toggle and reuses the same scan tile widgets.
class FolderViewPage extends StatefulWidget {
  final String folderName;

  const FolderViewPage({super.key, required this.folderName});

  @override
  State<FolderViewPage> createState() => _FolderViewPageState();
}

class _FolderViewPageState extends State<FolderViewPage> {
  List<Directory> _scanDirs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final dirs = await context
        .read<FinderProvider>()
        .listFolderScans(widget.folderName);
    if (!mounted) return;
    setState(() {
      _scanDirs = dirs;
      _loading = false;
    });
  }

  Future<void> _renameFolder() async {
    final newName = await RenameDialog.show(
      context,
      widget.folderName,
      title: 'Rename Folder',
      hint: 'Enter folder name',
    );
    if (newName == null || newName == widget.folderName || !mounted) return;

    try {
      await context
          .read<FinderProvider>()
          .renameFolder(widget.folderName, newName);
      if (mounted) {
        // Replace this route with the renamed folder so the URL stays accurate.
        context.pushReplacement('/folder/$newName');
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _deleteFolder() async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete Folder?',
      message: _scanDirs.isEmpty
          ? 'Delete this empty folder? This cannot be undone.'
          : 'This folder contains ${_scanDirs.length} scan(s). They will be moved to the root before the folder is deleted.',
    );
    if (!confirmed || !mounted) return;

    try {
      await context.read<FinderProvider>().deleteFolder(
            widget.folderName,
            moveContentsToRoot: _scanDirs.isNotEmpty,
          );
      if (mounted) {
        await context.read<LibraryProvider>().loadScans();
        if (mounted) {
          SnackbarUtils.showSuccess(context, 'Folder deleted.');
          context.pop();
        }
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Scaffold(
      body: Consumer2<FinderProvider, LibraryProvider>(
        builder: (context, finder, library, _) {
          final scansInFolder = library.scans
              .where((s) => s.folderName == widget.folderName)
              .toList();

          return SafeArea(
            top: false,
            child: CustomRefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  finder.loadFileSystem(),
                  library.loadScans(),
                ]);
                await _refresh();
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
                        widget.folderName,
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
                          if (v == 'rename') _renameFolder();
                          if (v == 'delete') _deleteFolder();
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
                  if (_loading || library.isLoading)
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
                        ? _buildGallerySliver(scansInFolder, library)
                        : _buildListSliver(scansInFolder),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGallerySliver(
    List<ScanModel> scansInFolder,
    LibraryProvider library,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (_, i) {
            final scan = scansInFolder[i];
            return ScanTileGallery(
              scan: scan,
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

  Widget _buildListSliver(List<ScanModel> scansInFolder) {
    return SliverPadding(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      sliver: SliverList.builder(
        itemCount: scansInFolder.length,
        itemBuilder: (_, i) {
          final scan = scansInFolder[i];
          return ScanTileList(
            scan: scan,
            onTap: () => ScanActions.openDetail(context, scan),
            onLongPress: () => ScanActions.showMoreSheet(context, scan),
            onMore: () => ScanActions.showMoreSheet(context, scan),
          );
        },
      ),
    );
  }
}
