import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../finder/providers/finder_provider.dart';
import '../../providers/search_provider.dart';
import 'package:intl/intl.dart';

class SearchFiltersSheet extends StatefulWidget {
  const SearchFiltersSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: context.read<SearchProvider>()),
          ChangeNotifierProvider.value(value: context.read<FinderProvider>()),
        ],
        child: const SearchFiltersSheet(),
      ),
    );
  }

  @override
  State<SearchFiltersSheet> createState() => _SearchFiltersSheetState();
}

class _SearchFiltersSheetState extends State<SearchFiltersSheet> {
  Future<void> _selectCustomDateRange(BuildContext context, SearchProvider search) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: search.startDate != null && search.endDate != null
          ? DateTimeRange(start: search.startDate!, end: search.endDate!)
          : null,
    );

    if (picked != null) {
      final adjustedEnd = DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59, 999);
      search.setDateFilter(picked.start, adjustedEnd);
    }
  }

  Future<void> _selectCustomPageCount(BuildContext context, SearchProvider search) async {
    final minController = TextEditingController(text: search.minPages?.toString() ?? '');
    final maxController = TextEditingController(text: search.maxPages?.toString() ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom Page Count'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: minController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Min'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: maxController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Max'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );

    if (result == true) {
      final min = int.tryParse(minController.text);
      final max = int.tryParse(maxController.text);
      search.setPageCountFilter(min, max);
    }
  }

  Widget _buildDateChip(String label, DateTime? start, DateTime? end, SearchProvider search) {
    final isSelected = search.startDate == start && search.endDate == end;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          search.setDateFilter(start, end);
        } else {
          search.setDateFilter(null, null);
        }
      },
    );
  }

  Widget _buildFolderChip(String folderId, String folderName, SearchProvider search) {
    final isSelected = search.selectedFolderIds.contains(folderId);
    return ChoiceChip(
      label: Text(folderName),
      selected: isSelected,
      onSelected: (selected) {
        search.toggleFolderFilter(folderId);
      },
    );
  }

  Widget _buildPageCountChip(String label, int? min, int? max, SearchProvider search) {
    final isSelected = search.minPages == min && search.maxPages == max;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          search.setPageCountFilter(min, max);
        } else {
          search.setPageCountFilter(null, null);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final search = context.watch<SearchProvider>();
    final finder = context.watch<FinderProvider>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    
    // Custom date label
    String customDateLabel = 'Custom Range';
    if (search.startDate != null && search.endDate != null && 
        !(search.startDate == today && search.endDate == endOfToday) &&
        !(search.startDate == today.subtract(const Duration(days: 7)) && search.endDate == endOfToday) &&
        !(search.startDate == today.subtract(const Duration(days: 30)) && search.endDate == endOfToday) &&
        !(search.startDate == today.subtract(const Duration(days: 180)) && search.endDate == endOfToday) &&
        !(search.startDate == today.subtract(const Duration(days: 365)) && search.endDate == endOfToday)) {
      final df = DateFormat('MMM d, yyyy');
      customDateLabel = '${df.format(search.startDate!)} - ${df.format(search.endDate!)}';
    }
    
    // Custom page label
    String customPageLabel = 'Custom';
    final hasCustomPages = (search.minPages != null || search.maxPages != null) &&
        !(search.minPages == 1 && search.maxPages == 1) &&
        !(search.minPages == 2 && search.maxPages == 5) &&
        !(search.minPages == 6 && search.maxPages == 10) &&
        !(search.minPages == 11 && search.maxPages == null);

    if (hasCustomPages) {
      if (search.minPages != null && search.maxPages != null) {
        customPageLabel = '${search.minPages}-${search.maxPages} pages';
      } else if (search.minPages != null) {
        customPageLabel = '${search.minPages}+ pages';
      } else if (search.maxPages != null) {
        customPageLabel = 'Up to ${search.maxPages} pages';
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkDivider : AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Filters', style: context.textTheme.titleLarge),
              TextButton(
                onPressed: () => search.clearFilters(),
                child: const Text('Clear All'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          Text('Date Range', style: context.textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildDateChip('Today', today, endOfToday, search),
              _buildDateChip('Past 7 days', today.subtract(const Duration(days: 7)), endOfToday, search),
              _buildDateChip('Past 30 days', today.subtract(const Duration(days: 30)), endOfToday, search),
              _buildDateChip('Past 6 months', today.subtract(const Duration(days: 180)), endOfToday, search),
              _buildDateChip('Past Year', today.subtract(const Duration(days: 365)), endOfToday, search),
              ActionChip(
                label: Text(customDateLabel),
                avatar: const Icon(Icons.date_range, size: 16),
                onPressed: () => _selectCustomDateRange(context, search),
                side: BorderSide(
                  color: customDateLabel != 'Custom Range' ? AppColors.primary : Colors.transparent,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          Text('Folders', style: context.textTheme.titleMedium),
          const SizedBox(height: 10),
          if (finder.folders.isEmpty)
            Text('No folders available', style: context.textTheme.bodyMedium?.copyWith(color: AppColors.textHint))
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Wrap(
                spacing: 8,
                children: finder.folders.map((f) => _buildFolderChip(f.id, f.folderName, search)).toList(),
              ),
            ),

          const SizedBox(height: 24),
          Text('Page Count', style: context.textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildPageCountChip('1 page', 1, 1, search),
              _buildPageCountChip('2-5 pages', 2, 5, search),
              _buildPageCountChip('6-10 pages', 6, 10, search),
              _buildPageCountChip('10+ pages', 11, null, search),
              ActionChip(
                label: Text(customPageLabel),
                avatar: const Icon(Icons.numbers, size: 16),
                onPressed: () => _selectCustomPageCount(context, search),
                side: BorderSide(
                  color: hasCustomPages ? AppColors.primary : Colors.transparent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
