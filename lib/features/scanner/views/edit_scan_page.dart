import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/delete_confirmation_dialog.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../finder/providers/finder_provider.dart';
import '../providers/scanner_provider.dart';
import '../../../core/widgets/discard_confirmation_dialog.dart';
import '../../../core/widgets/folder_picker_dialog.dart';
import '../../../core/widgets/pdf_loading_overlay.dart';
import '../../../core/widgets/remove_pages_sheet.dart';
import 'widgets/save_options_bar.dart';
import '../../../core/widgets/scan_page_thumbnail.dart';

/// Page shown after scanning OR after picking "Edit Scan" on a saved scan.
/// Allows reordering / adding / removing pages, renaming, picking a folder,
/// and saving as PDF (4-level quality slider). Edits to an existing scan
/// update Supabase in place; new scans insert a new row.
class EditScanPage extends StatefulWidget {
  const EditScanPage({super.key});

  @override
  State<EditScanPage> createState() => _EditScanPageState();
}

class _EditScanPageState extends State<EditScanPage> {
  late final TextEditingController _nameController;
  late final ValueNotifier<String> _saveStatusNotifier;
  final Set<int> _selectedIndices = {};
  bool _isSelectionMode = false;

  @override
  void initState() {
    super.initState();
    final scanner = context.read<ScannerProvider>();
    _nameController = TextEditingController(text: scanner.scanName);
    _saveStatusNotifier = ValueNotifier('Generating PDF...');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _saveStatusNotifier.dispose();
    super.dispose();
  }

  /// Handles all back/discard navigation in one place.
  /// Navigates BEFORE clearing scan data to avoid empty-state flash races.
  Future<void> _handleBack() async {
    final scanner = context.read<ScannerProvider>();

    if (scanner.isEditingExisting) {
      context.pop();
      scanner.discardScan();
      return;
    }

    if (scanner.pageCount == 0) {
      // Nothing to discard — pop back to wherever the user came from.
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/library');
      }
      scanner.discardScan();
      return;
    }

    final shouldDiscard = await DiscardConfirmationDialog.show(context);
    if (!shouldDiscard || !mounted) return;

    // Navigate first, then clean up in the background.
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/library');
    }
    scanner.discardScan();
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

    final confirm = await RemovePagesSheet.show(
      context,
      count: _selectedIndices.length,
    );

    if (confirm && mounted) {
      await context.read<ScannerProvider>().removePages(
        _selectedIndices.toList(),
        library: context.read<LibraryProvider>(),
      );
      setState(() {
        _selectedIndices.clear();
        _isSelectionMode = false;
      });
    }
  }

  Future<void> _deleteSinglePage(int index) async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete this page?',
      message:
          'The image will be removed permanently from this scan. This cannot be undone.',
      confirmLabel: 'Delete page',
    );
    if (!confirmed || !mounted) return;
    await context.read<ScannerProvider>().removePage(
      index,
      library: context.read<LibraryProvider>(),
    );
  }

  Future<void> _pickFolder() async {
    final finder = context.read<FinderProvider>();
    await finder.loadFolders();

    if (!mounted) return;

    final folderId = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FolderPickerDialog(),
    );

    if (mounted) context.read<ScannerProvider>().setTargetFolderId(folderId);
  }

  Future<void> _saveScan(PdfQuality quality) async {
    final scanner = context.read<ScannerProvider>();
    final library = context.read<LibraryProvider>();

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      SnackbarUtils.showError(context, 'Please enter a scan name.');
      return;
    }
    scanner.setScanName(name);

    // Duplicate-name guard — scoped to the *target* folder (per-folder
    // uniqueness). Skip when editing and neither the name nor the folder
    // changed (the row already owns this name in this folder).
    final targetFolderId = scanner.targetFolderId;
    final unchanged = scanner.isEditingExisting &&
        scanner.editingScan!.scanName == name &&
        scanner.editingScan!.folderId == targetFolderId;
    if (!unchanged &&
        library.scanNameExists(name, folderId: targetFolderId)) {
      SnackbarUtils.showError(
        context,
        'A scan with this name already exists in this folder.',
      );
      return;
    }

    _saveStatusNotifier.value = 'Generating PDF...';
    PdfLoadingOverlay.show(
      context,
      onCancel: scanner.cancelPdfGeneration,
      statusNotifier: _saveStatusNotifier,
    );

    final result = await scanner.saveScan(
      quality,
      onStatusUpdate: (status) => _saveStatusNotifier.value = status,
    );

    if (scanner.wasCancelled) return;

    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    if (result == null) {
      if (mounted && scanner.error != null) {
        ErrorHandler.handle(context, scanner.error!);
      }
      return;
    }

    if (!mounted) return;

    final updated = result['updatedScan'];
    if (updated is ScanModel) {
      // Edit branch — update library state in place.
      await library.updateScan(updated);
      if (mounted) {
        SnackbarUtils.showSuccess(context, 'Scan updated.');
        context.pop();
      }
      return;
    }

    // New scan branch.
    await library.insertScan(result);
    if (mounted) {
      SnackbarUtils.showSuccess(context, 'Scan saved successfully!');
      context.go('/library');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isSelectionMode
                ? '${_selectedIndices.length} selected'
                : (context.read<ScannerProvider>().isEditingExisting
                      ? 'Edit Scan'
                      : 'New Scan'),
          ),
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft),
            onPressed: _handleBack,
          ),
          actions: [
            if (_isSelectionMode)
              IconButton(
                icon: const Icon(LucideIcons.trash2, color: AppColors.error),
                onPressed: _deleteSelected,
              ),
            if (_isSelectionMode)
              IconButton(
                icon: const Icon(LucideIcons.x),
                onPressed: () {
                  setState(() {
                    _selectedIndices.clear();
                    _isSelectionMode = false;
                  });
                },
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Consumer<ScannerProvider>(
            builder: (_, scanner, _) {
              if (scanner.imagePaths.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No pages scanned. Add pages to continue.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Scan Name',
                        prefixIcon: Icon(LucideIcons.pencil),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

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
                              LucideIcons.folder,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                context
                                        .watch<FinderProvider>()
                                        .folderNameFor(scanner.targetFolderId) ??
                                    'Root (No folder)',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronRight,
                              color: AppColors.textHint,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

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
                          icon: const Icon(LucideIcons.camera, size: 18),
                          label: const Text('Add Pages'),
                        ),
                      ],
                    ),
                  ),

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
                          isSelectionMode: _isSelectionMode,
                          onTap: () {
                            if (_isSelectionMode) _toggleSelection(index);
                          },
                          onLongPress: () => _toggleSelection(index),
                          onDelete: () => _deleteSinglePage(index),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        bottomNavigationBar: Consumer<ScannerProvider>(
          builder: (_, scanner, _) {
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
