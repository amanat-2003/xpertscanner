import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/models/scan_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/scan_actions/delete_confirmation_dialog.dart';
import '../../library/providers/library_provider.dart';
import '../../finder/providers/finder_provider.dart';
import '../providers/scanner_provider.dart';
import 'widgets/discard_confirmation_dialog.dart';
import 'widgets/folder_picker_dialog.dart';
import 'widgets/pdf_loading_overlay.dart';
import 'widgets/remove_pages_sheet.dart';
import 'widgets/save_options_bar.dart';
import 'widgets/scan_page_thumbnail.dart';

/// Page shown after scanning OR when the user taps "Edit Scan" on a saved
/// scan card. Allows adding/removing pages, naming the scan, choosing a
/// folder, and saving as PDF.
///
/// Pass [scan] to edit an existing scan; omit it for a brand-new scan.
class EditScanPage extends StatefulWidget {
  /// When non-null, the page hydrates the staging area from this scan and
  /// saving will update its row instead of inserting a new one.
  final ScanModel? scan;

  const EditScanPage({super.key, this.scan});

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

    // If we were pushed with an existing scan, hydrate the provider before
    // first build so the user never sees the "No pages scanned" empty state.
    if (widget.scan != null) {
      scanner.loadExistingScan(widget.scan!);
      _nameController = TextEditingController(text: widget.scan!.scanName);
    } else {
      _nameController = TextEditingController(text: scanner.scanName);
    }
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

    // When editing an existing scan, back-out is non-destructive: any
    // page-level deletes the user already confirmed have already been
    // applied to disk individually. So skip the discard dialog.
    if (scanner.isEditingExisting) return true;

    final shouldDiscard = await DiscardConfirmationDialog.show(context);
    if (shouldDiscard) {
      await scanner.discardScan();
    }
    return shouldDiscard;
  }

  /// Per-page bin tap — confirm, then delete the file from disk and
  /// remove it from the provider's in-memory list.
  Future<void> _deletePage(int index) async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete this page?',
      message:
          'This page will be permanently removed from your scan. This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    await context.read<ScannerProvider>().removePage(index);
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

    // result is the folder name string, or null for root.
    // If it's a brand new folder, create it via finder provider.
    if (result != null && !folderNames.contains(result)) {
      await finder.createFolder(result);
    }

    context.read<ScannerProvider>().setTargetFolder(result);
  }

  Future<void> _saveScan(CompressionLevel level) async {
    final scanner = context.read<ScannerProvider>();
    final library = context.read<LibraryProvider>();

    // Validate scan name.
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      SnackbarUtils.showError(context, 'Please enter a scan name.');
      return;
    }
    scanner.setScanName(name);

    // For NEW scans, reject duplicate names. For edits, allow re-saving
    // under the same name (skip the duplicate check if the only match is
    // the scan currently being edited).
    final existingId = scanner.editingScan?.id;
    final clashes = library.scans.any(
      (s) =>
          s.scanName.toLowerCase() == name.toLowerCase() && s.id != existingId,
    );
    if (clashes) {
      SnackbarUtils.showError(
        context,
        'A scan with this name already exists. Please choose a different name.',
      );
      return;
    }

    final isEditingExisting = scanner.isEditingExisting;

    PdfLoadingOverlay.show(context, onCancel: scanner.cancelPdfGeneration);

    final metadata = await scanner.saveScan(level);

    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    if (metadata == null) {
      if (mounted && scanner.error != null) {
        ErrorHandler.handle(context, scanner.error!);
      }
      return;
    }

    if (!mounted) return;

    if (isEditingExisting) {
      // Build an updated ScanModel and persist via library provider.
      final updated = ScanModel(
        id: metadata['scan_id'] as String,
        scanName: metadata['scan_name'] as String,
        scanPath: metadata['scan_path'] as String,
        userId: widget.scan!.userId,
        folderName: metadata['folder_name'] as String?,
        noOfPages: metadata['no_of_pages'] as int,
        pageNamesInOrder: (metadata['page_names_in_order'] as List)
            .cast<String>(),
        pdfFilename: metadata['pdf_filename'] as String?,
        createdAt: widget.scan!.createdAt,
        updatedAt: DateTime.now(),
      );
      await library.updateScan(updated);
      if (mounted) {
        SnackbarUtils.showSuccess(context, 'Scan updated.');
        context.go('/library');
      }
      return;
    }

    await library.insertScan(metadata);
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
        body: SafeArea(
          child: Consumer<ScannerProvider>(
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
                          icon: const Icon(
                            Icons.add_a_photo_outlined,
                            size: 18,
                          ),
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
                            }
                          },
                          // Per-page bin button — confirms, then deletes from
                          // disk and provider state.
                          onDelete: _isSelectionMode
                              ? null
                              : () => _deletePage(index),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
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
