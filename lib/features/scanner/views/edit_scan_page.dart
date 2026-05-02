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
import 'widgets/discard_confirmation_dialog.dart';
import 'widgets/folder_picker_dialog.dart';
import 'widgets/pdf_loading_overlay.dart';
import 'widgets/remove_pages_sheet.dart';
import 'widgets/save_options_bar.dart';
import 'widgets/scan_page_thumbnail.dart';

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

  /// Intercept back button — confirm discard for new scans only. For edits,
  /// every change is already persisted, so back goes straight back.
  Future<bool> _onWillPop() async {
    final scanner = context.read<ScannerProvider>();
    if (scanner.isEditingExisting) return true;
    if (scanner.pageCount == 0) return true;

    final shouldDiscard = await DiscardConfirmationDialog.show(context);
    if (shouldDiscard) {
      await scanner.discardScan();
    }
    return shouldDiscard;
  }

  /// Routes back correctly: pop for edits (return to detail), go to /library
  /// for new scans so the navigator never gets stuck on the empty state.
  void _navigateBack() {
    final isEditing = context.read<ScannerProvider>().isEditingExisting;
    if (isEditing) {
      context.pop();
    } else {
      context.go('/library');
    }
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
    await context.read<ScannerProvider>().removePage(index);
  }

  Future<void> _pickFolder() async {
    final finder = context.read<FinderProvider>();
    await finder.loadFolders();

    if (!mounted) return;

    final folderNames = finder.folderNames;
    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FolderPickerDialog(existingFolders: folderNames),
    );

    if (result != null && !folderNames.contains(result)) {
      await finder.createFolder(result);
    }

    if (mounted) context.read<ScannerProvider>().setTargetFolder(result);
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

    // Duplicate-name guard — skip when editing if the name is unchanged.
    if (!(scanner.isEditingExisting && scanner.editingScan!.scanName == name)) {
      if (library.scanNameExists(name) &&
          (!scanner.isEditingExisting ||
              scanner.editingScan!.scanName != name)) {
        SnackbarUtils.showError(
          context,
          'A scan with this name already exists. Please choose a different name.',
        );
        return;
      }
    }

    PdfLoadingOverlay.show(context, onCancel: scanner.cancelPdfGeneration);

    final result = await scanner.saveScan(quality);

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
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final canPop = await _onWillPop();
        if (canPop && context.mounted) _navigateBack();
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
            icon: const Icon(Icons.arrow_back),
            onPressed: () async {
              final canPop = await _onWillPop();
              if (canPop && context.mounted) _navigateBack();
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
                        prefixIcon: Icon(Icons.edit_outlined),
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
                          icon: const Icon(
                            Icons.add_a_photo_outlined,
                            size: 18,
                          ),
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
