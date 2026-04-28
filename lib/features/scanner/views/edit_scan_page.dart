import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../library/providers/library_provider.dart';
import '../../finder/providers/finder_provider.dart';
import '../providers/scanner_provider.dart';
import 'widgets/discard_confirmation_dialog.dart';
import 'widgets/folder_picker_dialog.dart';
import 'widgets/pdf_loading_overlay.dart';
import 'widgets/save_options_bar.dart';
import 'widgets/scan_page_thumbnail.dart';

/// Page shown after scanning — allows adding/removing pages,
/// naming the scan, choosing a folder, and saving as PDF.
class EditScanPage extends StatefulWidget {
  const EditScanPage({super.key});

  @override
  State<EditScanPage> createState() => _EditScanPageState();
}

class _EditScanPageState extends State<EditScanPage> {
  late final TextEditingController _nameController;
  final Set<int> _selectedIndices = {};
  bool _isSelectionMode = false;

  @override
  void initState() {
    super.initState();
    final scanner = context.read<ScannerProvider>();
    _nameController = TextEditingController(text: scanner.scanName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Intercept back button — confirm discard if scan has pages.
  Future<bool> _onWillPop() async {
    final scanner = context.read<ScannerProvider>();
    if (scanner.pageCount == 0) return true;

    final shouldDiscard = await DiscardConfirmationDialog.show(context);
    if (shouldDiscard) {
      await scanner.discardScan();
    }
    return shouldDiscard;
  }

  void _toggleSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
        if (_selectedIndices.isEmpty) _isSelectionMode = false;
      } else {
        _selectedIndices.add(index);
        _isSelectionMode = true;
      }
    });
  }

  Future<void> _deleteSelected() async {
    if (_selectedIndices.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Pages?'),
        content: Text('Remove ${_selectedIndices.length} selected page(s)?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await context.read<ScannerProvider>().removePages(
        _selectedIndices.toList(),
      );
      setState(() {
        _selectedIndices.clear();
        _isSelectionMode = false;
      });
    }
  }

  Future<void> _pickFolder() async {
    final finder = context.read<FinderProvider>();
    await finder.loadFolders();

    if (!mounted) return;

    final folderNames = finder.folderNames;
    final result = await showDialog<String?>(
      context: context,
      builder: (_) => FolderPickerDialog(existingFolders: folderNames),
    );

    // result is the folder name string, or null for root.
    // If it's a brand new folder, create it via finder provider.
    if (result != null && !folderNames.contains(result)) {
      await finder.createFolder(result);
    }

    context.read<ScannerProvider>().setTargetFolder(result);
  }

  Future<void> _saveScan(PdfQuality quality) async {
    final scanner = context.read<ScannerProvider>();

    // Validate scan name.
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      SnackbarUtils.showError(context, 'Please enter a scan name.');
      return;
    }
    scanner.setScanName(name);

    // Check for duplicate name.
    final library = context.read<LibraryProvider>();
    if (library.scanNameExists(name)) {
      SnackbarUtils.showError(
        context,
        'A scan with this name already exists. Please choose a different name.',
      );
      return;
    }

    // Show loading overlay with cancel support.
    PdfLoadingOverlay.show(context, onCancel: scanner.cancelPdfGeneration);

    final metadata = await scanner.saveScan(quality);

    // Dismiss loading overlay.
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    if (metadata == null) {
      if (mounted && scanner.error != null) {
        ErrorHandler.handle(context, scanner.error!);
      }
      return;
    }

    // Save scan metadata to Supabase via library provider.
    if (mounted) {
      await library.insertScan(metadata);
      SnackbarUtils.showSuccess(context, 'Scan saved successfully!');
      // Navigate to library tab.
      context.go('/library');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final canPop = await _onWillPop();
        if (canPop && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isSelectionMode
                ? '${_selectedIndices.length} selected'
                : 'Edit Scan',
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              final canPop = await _onWillPop();
              if (canPop && context.mounted) context.pop();
            },
          ),
          actions: [
            if (_isSelectionMode)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
                onPressed: _deleteSelected,
              ),
            if (_isSelectionMode)
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() {
                    _selectedIndices.clear();
                    _isSelectionMode = false;
                  });
                },
              ),
          ],
        ),
        body: Consumer<ScannerProvider>(
          builder: (_, scanner, __) {
            if (scanner.imagePaths.isEmpty) {
              return const Center(
                child: Text('No pages scanned. Add pages to continue.'),
              );
            }

            return Column(
              children: [
                // ── Scan name input ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Scan Name',
                      prefixIcon: Icon(Icons.edit_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // ── Folder picker ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InkWell(
                    onTap: _pickFolder,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.folder_outlined,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              scanner.targetFolder ?? 'Root (No folder)',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppColors.textHint,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // ── Page count + Add Pages button ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text(
                        '${scanner.pageCount} page(s)',
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: scanner.isLoading
                            ? null
                            : () => scanner.addPages(),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                        label: const Text('Add Pages'),
                      ),
                    ],
                  ),
                ),

                // ── Image grid ──
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.7,
                        ),
                    itemCount: scanner.imagePaths.length,
                    itemBuilder: (_, index) {
                      return ScanPageThumbnail(
                        imagePath: scanner.imagePaths[index],
                        pageIndex: index,
                        isSelected: _selectedIndices.contains(index),
                        onTap: () {
                          if (_isSelectionMode) {
                            _toggleSelection(index);
                          } else {
                            // Long-press to enter selection mode.
                          }
                        },
                        onDelete: null,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),

        // ── Bottom save bar ──
        bottomNavigationBar: Consumer<ScannerProvider>(
          builder: (_, scanner, __) {
            if (scanner.imagePaths.isEmpty) return const SizedBox.shrink();
            return SaveOptionsBar(
              isLoading: scanner.isLoading,
              onSave: _saveScan,
            );
          },
        ),
      ),
    );
  }
}
