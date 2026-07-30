import 'package:lucide_icons/lucide_icons.dart';
import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/scan_actions.dart';
import '../../../core/utils/permission_utils.dart';
import '../../../core/widgets/user_avatar.dart';
import '../models/scan_model.dart';
import '../providers/library_provider.dart';
import '../../finder/providers/finder_provider.dart';
import '../../shell/providers/navigation_provider.dart';
import 'widgets/scan_card.dart';
import 'widgets/shimmer_scan_card.dart';
import 'search_scans_view.dart';

/// Library tab — date-grouped scan list with SliverAppBar, shimmer loader,
/// Lottie empty state, and custom pull-to-refresh.
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PermissionUtils.requestNotifications(context);
      context.read<LibraryProvider>().loadScans();
      // Folders feed the per-card folder label lookup.
      context.read<FinderProvider>().loadFolders();
    });
  }

  // ── Build helpers ──

  /// Flattens grouped scans into [String] labels and [ScanModel] items.
  List<Object> _flatList(Map<String, List<ScanModel>> groups) {
    final flat = <Object>[];
    for (final entry in groups.entries) {
      flat.add(entry.key);
      flat.addAll(entry.value);
    }
    return flat;
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.read<NavigationProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;

    return Consumer<LibraryProvider>(
      builder: (_, library, _) {
        // ── Shimmer loading state ──
        if (library.isLoading && library.scans.isEmpty) {
          return CustomScrollView(
            slivers: [
              _buildSliverAppBar(context),
              SliverPadding(
                padding: const EdgeInsets.only(top: 8, bottom: 100),
                sliver: SliverList.builder(
                  itemCount: 4,
                  itemBuilder: (_, _) => const ShimmerScanCard(),
                ),
              ),
            ],
          );
        }

        // ── Lottie empty state ──
        if (library.scans.isEmpty) {
          return CustomScrollView(
            slivers: [
              _buildSliverAppBar(context),
              SliverFillRemaining(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).padding.bottom + 80,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Lottie.asset(
                        'assets/lottie/empty_library.json',
                        width: MediaQuery.of(context).size.width * 0.5,
                        repeat: true,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          LucideIcons.scan,
                          size: 80,
                          color: isDark
                              ? AppColors.darkTextHint
                              : AppColors.textHint,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'No scans yet',
                        style: context.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap the scan button to get started',
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        // ── Grouped scan list ──
        final grouped = library.groupedScans;
        final flatItems = _flatList(grouped);

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            nav.onScroll(n);
            if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
              library.loadMoreScans();
            }
            return false;
          },
          child: CustomRefreshIndicator(
            onRefresh: library.loadScans,
            builder: (context, child, controller) {
              return AnimatedBuilder(
                animation: controller,
                builder: (_, _) {
                  return Stack(
                    children: [
                      // Custom indicator: rotating arc at the top.
                      if (controller.value > 0)
                        Positioned(
                          top: MediaQuery.of(context).padding.top + 8,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Transform.rotate(
                              angle: controller.value * 4 * 3.14159,
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  value: controller.isLoading
                                      ? null
                                      : controller.value.clamp(0.0, 1.0),
                                  strokeWidth: 2.5,
                                  color: accentColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Transform.translate(
                        offset: Offset(
                          0,
                          controller.value *
                              50 *
                              controller.value.clamp(0.0, 1.0),
                        ),
                        child: child,
                      ),
                    ],
                  );
                },
              );
            },
            child: CustomScrollView(
              slivers: [
                _buildSliverAppBar(context),
                SliverPadding(
                  padding: EdgeInsets.only(
                    top: 8,
                    bottom: MediaQuery.of(context).padding.bottom + 100,
                  ),
                  sliver: SliverList.builder(
                    itemCount: flatItems.length + (library.isFetchingMore ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i == flatItems.length) {
                        return const Column(
                          children: [
                            ShimmerScanCard(),
                            ShimmerScanCard(),
                            ShimmerScanCard(),
                          ],
                        );
                      }

                      final item = flatItems[i];
                      if (item is String) {
                        return _DateHeader(label: item);
                      }
                      final scan = item as ScanModel;
                      final isFirst = library.scans.first.id == scan.id;
                      return ScanCard(
                        key: ValueKey(scan.id),
                        scan: scan,
                        isExpanded: isFirst,
                        onTap: () => ScanActions.openDetail(context, scan),
                        onSharePdf: () => ScanActions.sharePdf(context, scan),
                        onSaveToGallery: () =>
                            ScanActions.saveImagesToGallery(context, scan),
                        onDelete: () => ScanActions.delete(context, scan),
                        onMore: () =>
                            ScanActions.showMoreSheet(context, scan),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  SliverAppBar _buildSliverAppBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : AppColors.background;
    final gradientEnd =
        isDark ? AppColors.darkSurface : const Color(0xFFEEF1F5);

    return SliverAppBar(
      pinned: true,
      floating: true,
      expandedHeight: 110,
      backgroundColor: bgColor,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 20, bottom: 14),
        title: Text(
          'Library',
          style: context.textTheme.titleLarge,
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bgColor, gradientEnd],
            ),
          ),
        ),
      ),
      actions: [
        Hero(
          tag: 'search-bar-hero',
          child: Material(
            type: MaterialType.transparency,
            child: IconButton(
              icon: const Icon(LucideIcons.search),
              onPressed: () {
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
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: UserAvatar(
            radius: 16,
            onTap: () => context.push(RoutePaths.settings),
          ),
        ),
      ],
    );
  }
}

/// Sticky date group header for the scan list.
class _DateHeader extends StatelessWidget {
  final String label;
  const _DateHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
        ),
      ),
    );
  }
}
