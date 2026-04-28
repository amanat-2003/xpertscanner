import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/cancellable_loading_overlay.dart';
import '../../library/providers/library_provider.dart';
import '../../pdf/providers/pdf_generation_provider.dart';
import '../providers/edit_scan_provider.dart';
import '../utils/pdf_quality.dart';
import 'widgets/discard_confirmation_dialog.dart';
import 'widgets/location_picker_sheet.dart';
import 'widgets/page_thumbnail_grid.dart';
import 'widgets/pdf_quality_selector.dart';
import 'widgets/scan_name_field.dart';

/// Heart of the save flow. Receives initial pages via go_router `extra`,
/// then lets the user reorder/add/remove and saves with the selected quality.
class EditScanScreen extends StatefulWidget {
  const EditScanScreen({super.key, required this.initialPages});

  final List<String> initialPages;

  @override
  State<EditScanScreen> createState() => _EditScanScreenState();
}

class _EditScanScreenState extends State<EditScanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final Set<int> _selected = {};
  bool _selectionMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<EditScanProvider>();
      provider.initialise(initialPages: widget.initialPages);
      _nameController.text = provider.scanName;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<bool> _confirmDiscard() async {
    if (context.read<EditScanProvider>().pages.isEmpty) return true;
    final confirmed = await DiscardConfirmationDialog.show(context);
    if (confirmed && mounted) {
      await context.read<EditScanProvider>().discard();
    }
    return confirmed;
  }

  void _toggleSelection(int index) {
    setState(() {
      if (_selected.contains(index)) {
        _selected.remove(index);
        if (_selected.isEmpty) _selectionMode = false;
      } else {
        _selected.add(index);
      }
    });
  }

  void _enterSelection(int index) {
    setState(() {
      _selectionMode = true;
      _selected.add(index);
    });
  }

  Future<void> _removeSelected() async {
    if (_selected.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove pages?'),
        content: Text('Remove ${_selected.length} page(s) from this scan?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(AppStrings.cancel)),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(AppStrings.delete)),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await context.read<EditScanProvider>().removePagesByIndex(_selected);
    setState(() {
      _selected.clear();
      _selectionMode = false;
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final provider = context.read<EditScanProvider>();
    provider.setName(_nameController.text);

    final saveResult = await provider.save();
    if (!mounted || saveResult == null) return;

    // Spawn the cancellable PDF isolate.
    final pdfProv = context.read<PdfGenerationProvider>();
    final library = context.read<LibraryProvider>();

    String? overlayContext;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        overlayContext = 'open';
        return PopScope(
          canPop: false,
          child: AnimatedBuilder(
            animation: pdfProv,
            builder: (_, _) {
              return CancellableLoadingOverlay(
                title: AppStrings.generatingPdf,
                progress: pdfProv.progress?.fraction,
                message: pdfProv.progress != null
                    ? 'Page ${pdfProv.progress!.completed} of ${pdfProv.progress!.total}'
                    : null,
                onCancel: () async {
                  await pdfProv.cancel();
                  if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                },
              );
            },
          ),
        );
      },
    );

    try {
      await pdfProv.generate(saveResult.pdfPayload);
      library.prependScan(saveResult.scan);
      if (!mounted) return;
      if (overlayContext != null) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      AppSnackbar.showInfo('Scan saved.');
      context.go(RoutePaths.library);
    } catch (e) {
      if (!mounted) {
        if (e is! CancelledException) AppSnackbar.showError(AppStrings.genericError);
        return;
      }
      if (overlayContext != null) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (e is CancelledException) {
        AppSnackbar.showInfo('PDF generation cancelled.');
      } else {
        AppSnackbar.showError(AppStrings.genericError);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EditScanProvider>();
    final pages = provider.pages;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (!ok) return;
        if (!context.mounted) return;
        context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              final ok = await _confirmDiscard();
              if (!ok) return;
              if (!context.mounted) return;
              context.pop();
            },
          ),
          title: Text(_selectionMode
              ? '${_selected.length} selected'
              : 'Edit scan'),
          actions: [
            if (_selectionMode)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: _removeSelected,
              )
            else ...[
              IconButton(
                icon: const Icon(Icons.add_a_photo_outlined),
                tooltip: AppStrings.addPages,
                onPressed: provider.addPagesViaScanner,
              ),
            ],
          ],
        ),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: pages.isEmpty
                    ? const Center(child: Text('Add at least one page.'))
                    : PageThumbnailGrid(
                        pages: pages,
                        selectedIndices: _selected,
                        selectionMode: _selectionMode,
                        onToggleSelect: _toggleSelection,
                        onLongPress: _enterSelection,
                        onReorder: provider.reorderPages,
                      ),
              ),
              _BottomEditPanel(
                nameController: _nameController,
                onSave: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomEditPanel extends StatelessWidget {
  const _BottomEditPanel({
    required this.nameController,
    required this.onSave,
  });

  final TextEditingController nameController;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EditScanProvider>();
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScanNameField(controller: nameController),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.folder_outlined),
            label: Text(provider.targetFolder?.displayName ??
                AppStrings.rootFolderLabel),
            onPressed: () => LocationPickerSheet.show(
              context,
              selectedFolder: provider.targetFolder,
              onSelected: provider.setTargetFolder,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PdfQualitySelector(
            value: provider.quality,
            onChanged: provider.setQuality,
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton.icon(
            onPressed: provider.saving || provider.pages.isEmpty ? null : onSave,
            icon: provider.saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              provider.quality == PdfQuality.original
                  ? AppStrings.saveAsOriginalPdf
                  : AppStrings.saveAsCompressedPdf,
            ),
          ),
        ],
      ),
    );
  }
}
