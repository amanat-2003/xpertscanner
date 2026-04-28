import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gal/gal.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../models/scan_model.dart';
import '../providers/library_provider.dart';
import 'widgets/delete_confirmation_dialog.dart';
import 'widgets/rename_dialog.dart';
import 'widgets/save_to_gallery_dialog.dart';
import 'widgets/scan_card.dart';
import 'widgets/scan_more_bottom_sheet.dart';

/// Library tab — shows the most recent scan in an expanded card,
/// followed by a list of older scans.
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LibraryProvider>().loadScans();
    });
  }

  // ── Actions ──

  Future<void> _sharePdf(ScanModel scan) async {
    try {
      if (scan.pdfFilename == null) {
        SnackbarUtils.showError(context, 'No PDF found for this scan.');
        return;
      }
      final fsDir = await FileUtils.fileSystemDir;
      final pdfPath =
          '${fsDir.parent.path}/${scan.scanPath}/pdf/${scan.pdfFilename}';
      final file = File(pdfPath);
      if (!file.existsSync()) {
        if (mounted) SnackbarUtils.showError(context, 'PDF file not found.');
        return;
      }
      await Share.shareXFiles([XFile(pdfPath)]);
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _saveToGallery(ScanModel scan) async {
    final indices = await SaveToGalleryDialog.show(context, scan.noOfPages);
    if (indices == null || indices.isEmpty) return;
    if (!mounted) return;

    final hasPermission = await PermissionUtils.requestPhotos(context);
    if (!hasPermission) return;

    try {
      final fsDir = await FileUtils.fileSystemDir;
      final scanDir = '${fsDir.parent.path}/${scan.scanPath}';

      for (final i in indices) {
        if (i < scan.pageNamesInOrder.length) {
          final imagePath = '$scanDir/${scan.pageNamesInOrder[i]}';
          await Gal.putImage(imagePath);
        }
      }

      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          '${indices.length} image(s) saved to gallery.',
        );
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _deleteScan(ScanModel scan) async {
    final confirmed = await DeleteConfirmationDialog.show(context);
    if (!confirmed || !mounted) return;

    try {
      await context.read<LibraryProvider>().deleteScan(scan);
      if (mounted) SnackbarUtils.showSuccess(context, 'Scan deleted.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _renameScan(ScanModel scan) async {
    final newName = await RenameDialog.show(context, scan.scanName);
    if (newName == null || newName == scan.scanName || !mounted) return;

    try {
      await context.read<LibraryProvider>().renameScan(scan.id, newName);
      if (mounted) SnackbarUtils.showSuccess(context, 'Scan renamed.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  void _moveScan(ScanModel scan) {
    context.push(RoutePaths.moveScan, extra: scan);
  }

  void _editScan(ScanModel scan) {
    // Navigate to edit scan page with existing scan data.
    context.push(RoutePaths.editScan, extra: scan);
  }

  void _showMoreOptions(ScanModel scan) {
    ScanMoreBottomSheet.show(
      context,
      onSharePdf: () => _sharePdf(scan),
      onSaveToGallery: () => _saveToGallery(scan),
      onEditScan: () => _editScan(scan),
      onRename: () => _renameScan(scan),
      onMove: () => _moveScan(scan),
      onDelete: () => _deleteScan(scan),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LibraryProvider>(
      builder: (_, library, __) {
        if (library.isLoading && library.scans.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (library.scans.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.document_scanner_outlined,
                  size: 64,
                  color: AppColors.textHint,
                ),
                const SizedBox(height: 16),
                Text(
                  'No scans yet',
                  style: context.textTheme.titleMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap the scan button to get started',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: AppColors.textHint,
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: library.loadScans,
          child: ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 100),
            itemCount: library.scans.length,
            itemBuilder: (_, index) {
              final scan = library.scans[index];
              return ScanCard(
                scan: scan,
                isExpanded: index == 0, // Featured scan is expanded.
                onSharePdf: () => _sharePdf(scan),
                onSaveToGallery: () => _saveToGallery(scan),
                onDelete: () => _deleteScan(scan),
                onMore: () => _showMoreOptions(scan),
              );
            },
          ),
        );
      },
    );
  }
}
