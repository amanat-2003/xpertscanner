import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../shell/providers/navigation_provider.dart';
import '../providers/finder_provider.dart';
import 'widgets/create_folder_dialog.dart';
import 'widgets/folder_tile.dart';
import 'widgets/scan_tile.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.9,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Consumer<FinderProvider>(
      builder: (context, finder, child) {
        final isEmpty = finder.folders.isEmpty && finder.scanDirs.isEmpty;
        final isShimmer = finder.isLoading && isEmpty;

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            context.read<NavigationProvider>().onScroll(n);
            return false;
          },
          child: CustomRefreshIndicator(
            onRefresh: finder.loadFileSystem,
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
                    IconButton(
                      icon: const Icon(Icons.create_new_folder_outlined),
                      onPressed: _createFolder,
                      tooltip: 'New Folder',
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: finder.loadFileSystem,
                      tooltip: 'Refresh',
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
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your saved scans and folders will appear here',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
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
                    padding: const EdgeInsets.all(12),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (_, index) {
                          if (index < finder.folders.length) {
                            final folder = finder.folders[index];
                            final name = folder.path.split('/').last;
                            return FolderTile(
                              folderName: name,
                              onTap: () {},
                            );
                          }
                          final scanDir =
                              finder.scanDirs[index - finder.folders.length];
                          final uuid = scanDir.path.split('/').last;
                          return ScanTile(scanUuid: uuid, onTap: () {});
                        },
                        childCount:
                            finder.folders.length + finder.scanDirs.length,
                      ),
                      gridDelegate: _kGridDelegate,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
