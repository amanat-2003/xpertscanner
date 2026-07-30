import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/scan_actions.dart';
import '../providers/search_provider.dart';
import 'widgets/scan_card.dart';
import 'widgets/search_filters_sheet.dart';

class SearchScansView extends StatefulWidget {
  const SearchScansView({super.key});

  @override
  State<SearchScansView> createState() => _SearchScansViewState();
}

class _SearchScansViewState extends State<SearchScansView> {
  final TextEditingController _searchController = TextEditingController();
  late final SearchProvider _searchProvider;

  @override
  void initState() {
    super.initState();
    _searchProvider = context.read<SearchProvider>();
  }

  @override
  void dispose() {
    _searchController.dispose();
    Future.microtask(() => _searchProvider.reset());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final search = context.watch<SearchProvider>();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Hero App Bar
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
                            hintText: 'Search scans, content...',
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
          style: TextStyle(color: AppColors.error),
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
      padding: const EdgeInsets.only(bottom: 100),
      itemCount: search.searchResults.length,
      itemBuilder: (context, index) {
        final scan = search.searchResults[index];
        final snippet = search.getSnippetFor(scan.id);
        final pageNum = search.getPageNumberFor(scan.id);

        return TweenAnimationBuilder<double>(
          key: ValueKey('search-res-${scan.id}'),
          tween: Tween(begin: 0.0, end: 1.0),
          // Artificial stagger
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
          child: ScanCard(
            scan: scan,
            displayMode: ScanCardDisplayMode.list,
            matchSnippet: snippet,
            matchPageNumber: pageNum,
            heroTagPrefix: 'search-',
            onTap: () => ScanActions.openDetail(context, scan),
            onSharePdf: () => ScanActions.sharePdf(context, scan),
            onSaveToGallery: () => ScanActions.saveImagesToGallery(context, scan),
            onDelete: () => ScanActions.delete(context, scan),
            onMore: () => ScanActions.showMoreSheet(context, scan),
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
        ),
      ],
    );
  }
}
