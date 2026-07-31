import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:xpert_reorderable_grid_view/xpert_reorderable_grid_view.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/utils/thumbnail_generator.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../../core/widgets/delete_confirmation_dialog.dart';
import '../../../core/widgets/discard_confirmation_dialog.dart';
import '../../../core/widgets/folder_picker_dialog.dart';
import '../../../core/widgets/remove_pages_sheet.dart';
import '../../../core/widgets/scan_page_thumbnail.dart';
import '../../finder/providers/finder_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../backup/services/thumbnail_sync_service.dart';
import '../repository/scanner_repository.dart';

/// Page shown right after a new scan. Owns the scan session entirely in local
/// state — scanned page paths (staged in temporary_scanned_images), scan name,
/// and target folder — with no ScannerProvider involvement. Lets the user
/// rename, pick a folder, add/remove pages, and save. Saving is not wired yet.
class NewScanPage extends StatefulWidget {
  final List<String> initialImagePaths;
  final String initialScanName;

  const NewScanPage({
    super.key,
    required this.initialImagePaths,
    required this.initialScanName,
  });

  @override
  State<NewScanPage> createState() => _NewScanPageState();
}

class _NewScanPageState extends State<NewScanPage> {
  late final TextEditingController _nameController;

  /// Full paths to staged page images (in temporary_scanned_images/).
  late List<String> _imagePaths;

  /// Target folder id (null = root). Display name resolved via FinderProvider.
  String? _folderId;

  final Set<int> _selectedIndices = {};
  bool _isSelectionMode = false;
  bool _isScanning = false;
  bool _isSaving = false;
  bool _isReordering = false;

  /// Stateless native-scanner wrapper, used to add more pages.
  final ScannerRepository _scanner = ScannerRepository();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialScanName);
    _imagePaths = List.of(widget.initialImagePaths);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Handles all back/discard navigation in one place. Navigates first, then
  /// clears staged images so there's no empty-state flash.
  Future<void> _handleBack() async {
    if (_imagePaths.isEmpty) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/library');
      }
      await FileUtils.clearTempScannedImages();
      return;
    }

    final shouldDiscard = await DiscardConfirmationDialog.show(context);
    if (!shouldDiscard || !mounted) return;

    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/library');
    }
    await FileUtils.clearTempScannedImages();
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

    // Delete descending so indices stay valid as we remove.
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
    String destPath,
  ) async {
    final pageNames = <String>[];
    for (final sourcePath in _imagePaths) {
      final fileName = sourcePath.split('/').last;
      await FileUtils.moveFile(sourcePath, '$destPath/$fileName');
      pageNames.add(fileName);
    }
    return pageNames;
  }

  /// Non-fatal — thumbnail failure must not block the save.
  Future<void> _generateThumbnail(String destPath, String firstPageName) async {
    try {
      await ThumbnailGenerator.clearExisting(destPath);
      final thumbIsolate = await ThumbnailGenerator.generate(
        sourceImagePath: '$destPath/$firstPageName',
        outputDir: destPath,
      );
      await thumbIsolate.result;
    } catch (_) {}
  }

  Future<void> _saveScan() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      SnackbarUtils.showError(context, 'Please enter a scan name.');
      return;
    }

    final library = context.read<LibraryProvider>();
    if (library.scanNameExists(name, folderId: _folderId)) {
      SnackbarUtils.showError(
        context,
        'A scan with this name already exists in this folder.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final scanId = UuidGenerator.generate();
      final destPath = await FileUtils.scanDirPath(scanId);
      await FileUtils.ensureDir(destPath);

      final pageNames = await _moveImagesFromTempToScanDirectory(destPath);
      await _generateThumbnail(destPath, pageNames.first);
      
      final thumbPath = '$destPath/${AppConstants.thumbnailSubDir}/thumb.jpg';
      if (await File(thumbPath).exists()) {
        ThumbnailSyncService.instance.queueUpload(scanId, thumbPath);
      }

      await FileUtils.clearTempScannedImages();

      await library.insertScan({
        'scan_id': scanId,
        'scan_name': name,
        'folder_id': _folderId,
        'no_of_pages': pageNames.length,
        'page_names_in_order': pageNames,
        'pdf_quality_level': null,
        'password': null,
        'scan_content_updated_at': DateTime.now().toUtc().toIso8601String(),
        'thumbnail_gd_backup_id': null,
      });

      if (mounted) {
        SnackbarUtils.showSuccess(context, 'Scan saved successfully!');
        context.pop();
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
                  : 'New Scan',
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
                            context
                                    .watch<FinderProvider>()
                                    .folderNameFor(_folderId) ??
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
                onPressed: (_imagePaths.isEmpty || _isSaving || _isReordering) ? null : _saveScan,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(_isReordering ? 'Reordering pages...' : 'Save Scan'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
