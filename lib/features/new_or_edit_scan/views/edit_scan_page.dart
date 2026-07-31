import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:xpert_reorderable_grid_view/xpert_reorderable_grid_view.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/utils/thumbnail_generator.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../../core/widgets/delete_confirmation_dialog.dart';
import '../../../core/widgets/folder_picker_dialog.dart';
import '../../../core/widgets/remove_pages_sheet.dart';
import '../../../core/widgets/scan_page_thumbnail.dart';
import '../../finder/providers/finder_provider.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../backup/services/thumbnail_sync_service.dart';
import '../repository/scanner_repository.dart';

/// Edit an existing scan. All pages (pre-existing and newly added) live in
/// the temp dir for the duration of the session. Popping — whether via back
/// button or the "Update Scan" button — always triggers an auto-save.
class EditScanPage extends StatefulWidget {
  final ScanModel initialScan;

  /// Paths already copied into tempScannedImagesDir by the caller before
  /// this page was pushed.
  final List<String> tempImagePaths;

  const EditScanPage({
    super.key,
    required this.initialScan,
    required this.tempImagePaths,
  });

  @override
  State<EditScanPage> createState() => _EditScanPageState();
}

class _EditScanPageState extends State<EditScanPage> {
  late final TextEditingController _nameController;
  late List<String> _imagePaths;
  late String? _folderId;

  final Set<int> _selectedIndices = {};
  bool _isSelectionMode = false;
  bool _isScanning = false;
  bool _isUpdating = false;
  bool _isReordering = false;

  final ScannerRepository _scanner = ScannerRepository();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialScan.scanName);
    _imagePaths = List.of(widget.tempImagePaths);
    _folderId = widget.initialScan.folderId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Back button and hardware back: auto-save when pages exist, otherwise ask
  /// to delete the scan entirely (no pages left = nothing to save).
  Future<void> _handleBack() async {
    if (_isUpdating) return;
    if (_imagePaths.isEmpty) {
      await _handleDiscardScan();
    } else {
      await _updateScan();
    }
  }

  Future<void> _handleDiscardScan() async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete this scan?',
      message:
          'All pages have been removed. Confirming will permanently delete this scan.',
      confirmLabel: 'Delete Scan',
    );
    if (!confirmed) return;
    await _deleteScan();
  }

  Future<void> _deleteScan() async {
    final library = context.read<LibraryProvider>();
    setState(() => _isUpdating = true);
    try {
      await FileUtils.clearTempScannedImages();
      await library.deleteScan(widget.initialScan);
      if (mounted) context.go('/library');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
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

  Future<void> _addPages() async {
    setState(() => _isScanning = true);
    try {
      final newPaths = await _scanner.scanAdditionalPages();
      if (!mounted) return;
      setState(() => _imagePaths.addAll(newPaths));
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedIndices.isEmpty) return;

    final confirm = await RemovePagesSheet.show(
      context,
      count: _selectedIndices.length,
    );
    if (!confirm) return;

    final sorted = _selectedIndices.toList()..sort((a, b) => b.compareTo(a));
    for (final i in sorted) {
      if (i >= 0 && i < _imagePaths.length) {
        final file = File(_imagePaths.removeAt(i));
        if (await file.exists()) await file.delete();
      }
    }
    setState(() {
      _selectedIndices.clear();
      _isSelectionMode = false;
    });
  }

  Future<void> _deleteSinglePage(int index) async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete this page?',
      message:
          'The image will be removed permanently from this scan. This cannot be undone.',
      confirmLabel: 'Delete page',
    );
    if (!confirmed) return;
    if (index < 0 || index >= _imagePaths.length) return;

    final file = File(_imagePaths.removeAt(index));
    if (await file.exists()) await file.delete();
    setState(() {});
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

    if (mounted) setState(() => _folderId = folderId);
  }

  Future<List<String>> _moveImagesFromTempToScanDirectory(
    String scanDir,
  ) async {
    final pageNames = <String>[];
    for (final tempPath in _imagePaths) {
      final fileName = tempPath.split('/').last;
      await FileUtils.moveFile(tempPath, '$scanDir/$fileName');
      pageNames.add(fileName);
    }
    return pageNames;
  }

  /// Non-fatal — thumbnail failure must not block the update.
  Future<void> _generateThumbnail(String scanDir, String firstPageName) async {
    try {
      await ThumbnailGenerator.clearExisting(scanDir);
      final thumbIsolate = await ThumbnailGenerator.generate(
        sourceImagePath: '$scanDir/$firstPageName',
        outputDir: scanDir,
      );
      await thumbIsolate.result;
    } catch (_) {}
  }

  Future<void> _updateScan() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      SnackbarUtils.showError(context, 'Please enter a scan name.');
      return;
    }
    if (_imagePaths.isEmpty) {
      SnackbarUtils.showError(context, 'Add at least one page.');
      return;
    }

    final library = context.read<LibraryProvider>();
    if (library.scanNameExists(
      name,
      folderId: _folderId,
      excludeScanId: widget.initialScan.id,
    )) {
      SnackbarUtils.showError(
        context,
        'A scan with this name already exists in this folder.',
      );
      return;
    }

    setState(() => _isUpdating = true);
    try {
      final scanDir = await FileUtils.scanDirPath(widget.initialScan.id);

      await FileUtils.deleteDirectory(scanDir);
      await FileUtils.ensureDir(scanDir);

      final pageNames = await _moveImagesFromTempToScanDirectory(scanDir);
      await _generateThumbnail(scanDir, pageNames.first);

      await FileUtils.clearTempScannedImages();

      bool contentChanged = false;
      if (pageNames.length != widget.initialScan.pageNamesInOrder.length) {
        contentChanged = true;
      } else {
        for (int i = 0; i < pageNames.length; i++) {
          if (pageNames[i] != widget.initialScan.pageNamesInOrder[i]) {
            contentChanged = true;
            break;
          }
        }
      }
      
      String? thumbnailGdBackupId = widget.initialScan.thumbnailGdBackupId;
      if (contentChanged) {
        thumbnailGdBackupId = null;
        final thumbPath = '$scanDir/${AppConstants.thumbnailSubDir}/thumb.jpg';
        if (await File(thumbPath).exists()) {
          ThumbnailSyncService.instance.queueUpload(widget.initialScan.id, thumbPath);
        }
      }

      await library.updateScan(
        ScanModel(
          id: widget.initialScan.id,
          scanName: name,
          userId: widget.initialScan.userId,
          folderId: _folderId,
          noOfPages: pageNames.length,
          pageNamesInOrder: pageNames,
          pdfQualityLevel: widget.initialScan.pdfQualityLevel,
          password: widget.initialScan.password,
          scanGdBackupId: widget.initialScan.scanGdBackupId,
          lastBackedUpAt: widget.initialScan.lastBackedUpAt,
          scanContentUpdatedAt: contentChanged ? DateTime.now() : widget.initialScan.scanContentUpdatedAt,
          lastOcrAt: contentChanged ? null : widget.initialScan.lastOcrAt,
          thumbnailGdBackupId: thumbnailGdBackupId,
          createdAt: widget.initialScan.createdAt,
          updatedAt: DateTime.now(),
        ),
        clearThumbnailGdBackupId: contentChanged,
      );

      if (mounted) context.go('/library');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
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
          title: AnimatedSwitcher(
            duration: AppConstants.animationDurationSlow,
            child: Text(
              _isSelectionMode
                  ? '${_selectedIndices.length} selected'
                  : 'Edit Scan',
              key: ValueKey<bool>(_isSelectionMode),
            ),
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
            AnimatedSwitcher(
              duration: AppConstants.animationDurationSlow,
              child: _isSelectionMode
                  ? IconButton(
                      key: const ValueKey('cancel_select'),
                      icon: const Icon(LucideIcons.x),
                      onPressed: () {
                        setState(() {
                          _selectedIndices.clear();
                          _isSelectionMode = false;
                        });
                      },
                    )
                  : TextButton(
                      key: const ValueKey('enter_select'),
                      onPressed: () {
                        setState(() {
                          _isSelectionMode = true;
                        });
                      },
                      child: const Text('Select'),
                    ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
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
                            context.watch<FinderProvider>().folderNameFor(
                                  _folderId,
                                ) ??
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
                      '${_imagePaths.length} page(s)',
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _isScanning ? null : _addPages,
                      icon: const Icon(LucideIcons.camera, size: 18),
                      label: const Text('Add Pages'),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _imagePaths.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No pages yet. Tap "Add Pages" to get started.',
                            textAlign: TextAlign.center,
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    : _isSelectionMode
                        ? GridView.builder(
                            padding: const EdgeInsets.all(12),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  childAspectRatio: 0.7,
                                ),
                            itemCount: _imagePaths.length,
                            itemBuilder: (_, index) {
                              final path = _imagePaths[index];
                              return ScanPageThumbnail(
                                key: ValueKey(path),
                                imagePath: path,
                                pageIndex: index,
                                isSelected: _selectedIndices.contains(index),
                                isSelectionMode: _isSelectionMode,
                                onTap: () {
                                  if (_isSelectionMode) _toggleSelection(index);
                                },
                                onDelete: () => _deleteSinglePage(index),
                              );
                            },
                          )
                        : Listener(
                            onPointerUp: (_) {
                              if (_isReordering) {
                                setState(() => _isReordering = false);
                                HapticFeedback.heavyImpact();
                              }
                            },
                            child: ReorderableGridView.builder(
                              padding: const EdgeInsets.all(12),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    childAspectRatio: 0.7,
                                  ),
                              itemCount: _imagePaths.length,
                              onDragStart: (_) {
                                setState(() => _isReordering = true);
                                HapticFeedback.heavyImpact();
                              },
                              dragWidgetBuilderV2: DragWidgetBuilderV2(
                                isScreenshotDragWidget: false,
                                builder: (index, child, screenshot) {
                                  return Material(
                                    elevation: 8,
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Transform.scale(
                                      scale: 1.15,
                                      child: child,
                                    ),
                                  );
                                },
                              ),
                              onReorder: (oldIndex, newIndex) {
                                setState(() {
                                  final path = _imagePaths.removeAt(oldIndex);
                                  _imagePaths.insert(newIndex, path);
                                  _selectedIndices.clear();
                                  _isSelectionMode = false;
                                });
                              },
                              itemBuilder: (_, index) {
                                final path = _imagePaths[index];
                                return ScanPageThumbnail(
                                  key: ValueKey(path),
                                  imagePath: path,
                                  pageIndex: index,
                                  isSelected: _selectedIndices.contains(index),
                                  isSelectionMode: _isSelectionMode,
                                  onTap: () {
                                    if (_isSelectionMode) _toggleSelection(index);
                                  },
                                  onDelete: () => _deleteSinglePage(index),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),

        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: BouncyTapButton(
                variant: ButtonVariant.primary,
                onPressed: _isUpdating || _imagePaths.isEmpty || _isReordering
                    ? null
                    : _updateScan,
                child: _isUpdating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(_isReordering ? 'Reordering pages...' : 'Update Scan'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
