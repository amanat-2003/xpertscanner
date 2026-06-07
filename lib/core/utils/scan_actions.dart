import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../constants/route_paths.dart';
import '../error/error_handler.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/rename_dialog.dart';
import '../widgets/save_to_gallery_dialog.dart';
import '../widgets/scan_more_bottom_sheet.dart';
import 'file_utils.dart';
import 'pdf_export_flow.dart';
import 'permission_utils.dart';
import 'snackbar_utils.dart';

import '../../features/library/models/scan_model.dart';
import '../../features/library/providers/library_provider.dart';
import '../../features/scanner/providers/scanner_provider.dart';

/// Single source of truth for scan actions exposed to multiple features
/// (Library cards, Finder long-press, Scan-detail page).
///
/// Each helper takes the current [BuildContext] + [ScanModel] and handles
/// permissions, dialogs, snackbars, and provider/repository calls.
class ScanActions {
  ScanActions._();

  // ── Share PDF ──
  /// Thin wrapper around [PdfExportFlow.prepare]. Reuses the same rich
  /// pipeline as the Scan Detail action-bar Share PDF button — picker,
  /// generation overlay, cancellation, persistence — then hands the
  /// resulting PDF to the system share sheet.
  static Future<void> sharePdf(BuildContext context, ScanModel scan) async {
    final path = await PdfExportFlow.prepare(context, scan);
    if (path == null || !context.mounted) return;
    try {
      HapticFeedback.lightImpact();
      // Copy to a temp file named after the Scan so the recipient sees a
      // friendly name instead of the internal basename (e.g. 1719456_compressed_high.pdf).
      final safeName = PdfExportFlow.sanitizeFilenameForSave(scan.scanName);
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$safeName.pdf');
      await File(path).copy(tempFile.path);
      await Share.shareXFiles([XFile(tempFile.path)]);
      tempFile.deleteSync();
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Save PDF to device ──
  /// Runs the shared [PdfExportFlow.prepare] pipeline to obtain a PDF at
  /// the user-selected quality, then presents the OS save picker
  /// (UIDocumentPickerViewController on iOS, ACTION_CREATE_DOCUMENT on
  /// Android) via `file_picker`. The picker's filename field is pre-filled
  /// with `<sanitisedScanName>.pdf` so the user can rename and choose a
  /// folder before confirming. The overlay is always dismissed before the
  /// save dialog opens — they never overlap. A fresh PDF generated during
  /// this invocation stays cached as the Scan's current `pdfFilename`
  /// even if the save dialog is then cancelled.
  static Future<void> savePdfToDevice(
    BuildContext context,
    ScanModel scan,
  ) async {
    final path = await PdfExportFlow.prepare(context, scan);
    if (path == null || !context.mounted) return;

    try {
      final bytes = await File(path).readAsBytes();
      if (!context.mounted) return;
      final fileName =
          '${PdfExportFlow.sanitizeFilenameForSave(scan.scanName)}.pdf';
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Save PDF to device',
        fileName: fileName,
        bytes: bytes,
      );
      if (savedPath == null || !context.mounted) return;
      HapticFeedback.lightImpact();
      SnackbarUtils.showSuccess(context, 'Saved to device');
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Save Images to Gallery ──
  /// If [pageIndices] is null, prompts the user to pick which pages to save.
  static Future<void> saveImagesToGallery(
    BuildContext context,
    ScanModel scan, {
    List<int>? pageIndices,
  }) async {
    HapticFeedback.lightImpact();
    final indices =
        pageIndices ?? await SaveToGalleryDialog.show(context, scan.noOfPages);
    if (indices == null || indices.isEmpty) return;
    if (!context.mounted) return;

    final hasPermission = await PermissionUtils.requestPhotos(context);
    if (!hasPermission || !context.mounted) return;

    try {
      final scanDir = await FileUtils.scanDirPath(scan.id);

      for (final i in indices) {
        if (i < scan.pageNamesInOrder.length) {
          final imagePath = '$scanDir/${scan.pageNamesInOrder[i]}';
          await Gal.putImage(imagePath);
        }
      }

      if (context.mounted) {
        HapticFeedback.mediumImpact();
        SnackbarUtils.showSuccess(
          context,
          '${indices.length} image(s) saved to gallery.',
        );
      }
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Rename ──
  static Future<void> rename(BuildContext context, ScanModel scan) async {
    final newName = await RenameDialog.show(context, scan.scanName);
    if (newName == null || newName == scan.scanName || !context.mounted) return;

    try {
      await context.read<LibraryProvider>().renameScan(scan, newName);
      if (context.mounted) SnackbarUtils.showSuccess(context, 'Scan renamed.');
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Delete ──
  static Future<void> delete(BuildContext context, ScanModel scan) async {
    final confirmed = await DeleteConfirmationDialog.show(context);
    if (!confirmed || !context.mounted) return;

    try {
      await context.read<LibraryProvider>().deleteScan(scan);
      if (context.mounted) SnackbarUtils.showSuccess(context, 'Scan deleted.');
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Move ──
  static void move(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.moveScan, extra: scan);
  }

  // ── Edit Scan ──
  /// Loads the existing scan's pages/metadata into [ScannerProvider] then
  /// pushes the Edit Scan page so the user can add/remove pages or rename.
  /// Saving from there updates the same scan in place.
  static Future<void> edit(BuildContext context, ScanModel scan) async {
    await context.read<ScannerProvider>().loadExistingScan(scan);
    if (context.mounted) context.push(RoutePaths.editScan);
  }

  // ── Open detail ──
  static void openDetail(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.scanDetail, extra: scan);
  }

  // ── Combined "More" sheet ──
  static void showMoreSheet(BuildContext context, ScanModel scan) {
    ScanMoreBottomSheet.show(
      context,
      onSharePdf: () => sharePdf(context, scan),
      onSavePdfToDevice: () => savePdfToDevice(context, scan),
      onSaveToGallery: () => saveImagesToGallery(context, scan),
      onEditScan: () => edit(context, scan),
      onRename: () => rename(context, scan),
      onMove: () => move(context, scan),
      onDelete: () => delete(context, scan),
    );
  }
}
