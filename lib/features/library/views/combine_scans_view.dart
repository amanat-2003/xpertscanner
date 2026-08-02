import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/scan_thumbnail_v2.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/scan_model.dart';
import '../providers/search_provider.dart';
import 'widgets/scan_card.dart';
import 'widgets/search_filters_sheet.dart';

class CombineScansView extends StatefulWidget {
  final ScanModel? initialScan;

  const CombineScansView({super.key, this.initialScan});

  @override
  State<CombineScansView> createState() => _CombineScansViewState();
}

class _CombineScansViewState extends State<CombineScansView> {
  final TextEditingController _searchController = TextEditingController();
  late final SearchProvider _searchProvider;
  final List<ScanModel> _selectedScans = [];
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _searchProvider = context.read<SearchProvider>();
    if (widget.initialScan != null) {
      _selectedScans.add(widget.initialScan!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    Future.microtask(() => _searchProvider.reset());
    super.dispose();
  }

  void _toggleSelection(ScanModel scan) {
    setState(() {
      final index = _selectedScans.indexWhere((s) => s.id == scan.id);
      if (index >= 0) {
        _selectedScans.removeAt(index);
        HapticFeedback.lightImpact();
      } else {
        _selectedScans.add(scan);
        HapticFeedback.lightImpact();
      }
    });
  }

  void _removeSelection(int index) {
    setState(() {
      _selectedScans.removeAt(index);
      HapticFeedback.lightImpact();
    });
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final scan = _selectedScans.removeAt(oldIndex);
      _selectedScans.insert(newIndex, scan);
      HapticFeedback.mediumImpact();
    });
  }

  Future<void> _handleCombine() async {
    if (_selectedScans.length < 2) return;

    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      final tempDir = await FileUtils.tempScannedImagesDir;
      await FileUtils.clearTempScannedImages();

      final tempPaths = <String>[];
      for (final scan in _selectedScans) {
        final scanPath = await FileUtils.scanDirPath(scan.id);
        for (final pageName in scan.pageNamesInOrder) {
          final originalFile = File('$scanPath/$pageName');
          if (await originalFile.exists()) {
            final newFileName = '${UuidGenerator.generate()}.jpg';
            final newFilePath = '${tempDir.path}/$newFileName';
            await originalFile.copy(newFilePath);
            tempPaths.add(newFilePath);
          }
        }
      }

      if (mounted) {
        final defaultName = 'Combined - ${_selectedScans.first.scanName}';
        context.pushReplacement(
          RoutePaths.newScan,
          extra: (imagePaths: tempPaths, scanName: defaultName),
        );
      }
    } catch (e) {
      debugPrint('Error combining scans: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to combine scans: $e')),
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final search = context.watch<SearchProvider>();

    return PopScope(
      canPop: !_isProcessing,
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  // Hero App Bar with Search & Filters
                  Hero(
                    tag: 'search-bar-hero',
                    child: Material(
                      type: MaterialType.transparency,
                      child: Container(
                        margin: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(LucideIcons.arrowLeft),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                autofocus: true,
                                decoration: InputDecoration(
                                  hintText: 'Search scans to combine...',
                                  hintStyle: TextStyle(
                                    color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                                  ),
                                  border: InputBorder.none,
                                ),
                                onChanged: (val) => search.performSearch(val),
                              ),
                            ),
                            if (_searchController.text.isNotEmpty)
                              IconButton(
                                icon: const Icon(LucideIcons.x, size: 20),
                                onPressed: () {
                                  _searchController.clear();
                                  search.performSearch('');
                                },
                              ),
                            IconButton(
                              icon: Badge(
                                isLabelVisible: search.startDate != null || search.selectedFolderIds.isNotEmpty || search.minPages != null,
                                child: const Icon(LucideIcons.slidersHorizontal),
                              ),
                              onPressed: () => SearchFiltersSheet.show(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Results Area
                  Expanded(
                    child: _buildBody(context, search, isDark),
                  ),

                  // Bottom Selection Strip
                  _buildBottomStrip(context, isDark),
                ],
              ),
            ),
            if (_isProcessing)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.4),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 16),
                          Text(
                            'Combining Scans...',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, SearchProvider search, bool isDark) {
    if (search.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (search.error != null) {
      return Center(
        child: Text(
          'Error: ${search.error}',
          style: const TextStyle(color: AppColors.error),
        ),
      );
    }

    if (search.searchResults.isEmpty) {
      if (search.searchQuery.isEmpty && 
          search.startDate == null && 
          search.selectedFolderIds.isEmpty && 
          search.minPages == null) {
        return _buildEmptyState(
          isDark, 
          'Search Library', 
          'Type to search by name or document content.',
        );
      }
      return _buildEmptyState(
        isDark, 
        'No results found', 
        'Try adjusting your search query or filters.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
      itemCount: search.searchResults.length,
      itemBuilder: (context, index) {
        final scan = search.searchResults[index];
        final snippet = search.getSnippetFor(scan.id);
        final pageNum = search.getPageNumberFor(scan.id);
        final isSelected = _selectedScans.any((s) => s.id == scan.id);

        return TweenAnimationBuilder<double>(
          key: ValueKey('search-res-${scan.id}'),
          tween: Tween(begin: 0.0, end: 1.0),
          duration: Duration(milliseconds: 300 + (index * 50).clamp(0, 500)),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(
                opacity: value,
                child: child,
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Stack(
              children: [
                ScanCard(
                  scan: scan,
                  displayMode: ScanCardDisplayMode.list,
                  matchSnippet: snippet,
                  matchPageNumber: pageNum,
                  heroTagPrefix: 'combine-',
                  onTap: () => _toggleSelection(scan),
                ),
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: isSelected ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: IgnorePointer(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primary, width: 2),
                        ),
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(LucideIcons.check, color: Colors.white, size: 16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(bool isDark, String title, String subtitle) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          LucideIcons.search,
          size: 64,
          color: isDark ? AppColors.darkTextHint : AppColors.textHint,
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: context.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: context.textTheme.bodyMedium?.copyWith(
            color: isDark ? AppColors.darkTextHint : AppColors.textHint,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildBottomStrip(BuildContext context, bool isDark) {
    final hasSelection = _selectedScans.isNotEmpty;

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      child: !hasSelection
          ? const SizedBox.shrink()
          : Container(
              padding: const EdgeInsets.only(top: 16, bottom: 24, left: 16, right: 16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 135,
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                      child: ReorderableListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        onReorder: _onReorder,
                        itemCount: _selectedScans.length,
                        proxyDecorator: (child, index, animation) {
                          return Material(
                            color: Colors.transparent,
                            child: Transform.scale(
                              scale: 1.05,
                              child: child,
                            ),
                          );
                        },
                        itemBuilder: (context, index) {
                          final scan = _selectedScans[index];
                          return _buildDraggableThumbnail(scan, index);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _selectedScans.length >= 2 && !_isProcessing
                          ? _handleCombine
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.3),
                      ),
                      child: _isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              'Combine ${_selectedScans.length} Scans',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildDraggableThumbnail(ScanModel scan, int index) {
    return Padding(
      key: ValueKey(scan.id),
      padding: const EdgeInsets.only(right: 12, top: 6, bottom: 6),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 80,
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ScanThumbnailV2(scan: scan, fit: BoxFit.cover),
            ),
          ),
          
          // Number badge
          Positioned(
            top: -6,
            left: -6,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          // Remove button
          Positioned(
            top: -6,
            right: -6,
            child: BouncyTap(
              onTap: () => _removeSelection(index),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.x,
                  color: Colors.white,
                  size: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
