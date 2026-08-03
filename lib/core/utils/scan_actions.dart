import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';

import '../constants/route_paths.dart';
import '../error/error_handler.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/password_dialog.dart';
import '../widgets/rename_dialog.dart';
import '../widgets/save_to_gallery_dialog.dart';
import '../widgets/scan_more_bottom_sheet.dart';
import 'file_utils.dart';
import 'pdf_export_flow.dart';
import 'office_export_flow.dart';
import 'permission_utils.dart';
import 'snackbar_utils.dart';

import '../../features/library/models/scan_model.dart';
import '../../features/library/providers/library_provider.dart';
import '../../features/library/providers/search_provider.dart';
import '../../features/backup/providers/backup_provider.dart';
import '../../features/library/providers/ocr_provider.dart';
import '../../features/finder/providers/finder_provider.dart';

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
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Export Document (Word/PPT) ──
  static Future<void> exportDocument(BuildContext context, ScanModel scan) async {
    final path = await OfficeExportFlow.prepare(context, scan);
    if (path == null || !context.mounted) return;
    try {
      HapticFeedback.lightImpact();
      await Share.shareXFiles([XFile(path)]);
      // The file was generated in a temp dir and will be cleaned up eventually,
      // or we can optionally delete it after share completes.
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Print PDF ──
  /// Runs the [PdfExportFlow.prepare] pipeline to obtain a PDF at the
  /// user-selected quality, reads it into bytes, and triggers the OS native
  /// print dialog via `printing` package.
  static Future<void> printPdf(BuildContext context, ScanModel scan) async {
    final path = await PdfExportFlow.prepare(context, scan);
    if (path == null || !context.mounted) return;

    try {
      final file = File(path);
      if (!await file.exists()) return;

      final bytes = await file.readAsBytes();
      if (!context.mounted) return;

      // The layoutPdf returns immediately on some platforms but waits on others
      // for the print dialog to close. The Future catches underlying native errors.
      Printing.layoutPdf(
        onLayout: (format) async => bytes,
        name: scan.scanName,
      ).catchError((dynamic e) {
        if (context.mounted) {
          ErrorHandler.handle(context, Exception('Printing failed: $e'));
        }
        return false;
      });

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
      if (context.mounted) {
        // Create an updated scan model for SearchProvider sync
        final updatedScan = scan.copyWith(scanName: newName);
        context.read<SearchProvider>().updateScanInMemory(updatedScan);
        context.read<FinderProvider>().updateScanInMemory(updatedScan);
        SnackbarUtils.showSuccess(context, 'Scan renamed.');
      }
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Set Password ──
  static Future<bool> setPassword(BuildContext context, ScanModel scan) async {
    final hasExisting = scan.password != null && scan.password!.isNotEmpty;
    final newPass = await PasswordDialog.show(context, hasExisting: hasExisting);
    
    if (newPass == null || !context.mounted) return false;

    // Delete all existing PDFs in the scan's pdf folder so next export is fresh
    await FileUtils.clearPdfDirectory(scan.id);

    try {
      final updated = scan.copyWith(
        password: newPass.isEmpty ? null : newPass,
        clearPassword: newPass.isEmpty,
        clearPdfQualityLevel: true,
      );
      if (!context.mounted) return false;
      await context.read<LibraryProvider>().updateScan(updated);
      
      if (context.mounted) {
        context.read<SearchProvider>().updateScanInMemory(updated);
        context.read<FinderProvider>().updateScanInMemory(updated);
        if (newPass.isEmpty) {
          SnackbarUtils.showSuccess(context, 'Password removed. PDF cache cleared.');
        } else {
          SnackbarUtils.showSuccess(context, 'Password set. Export PDF to apply.');
        }
      }
      return true;
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
      return false;
    }
  }

  // ── Delete ──
  static Future<void> delete(BuildContext context, ScanModel scan) async {
    final confirmed = await DeleteConfirmationDialog.show(context);
    if (!confirmed || !context.mounted) return;

    BuildContext? loadingCtx;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        loadingCtx = ctx;
        return const Dialog(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text('Deleting…'),
              ],
            ),
          ),
        );
      },
    );

    try {
      // Best-effort foreground drive deletion
      await context.read<BackupProvider>().deleteScanFromDrive(scan.id);
      
      if (!context.mounted) return;
      await context.read<LibraryProvider>().deleteScan(scan);

      if (loadingCtx != null && loadingCtx!.mounted) {
        Navigator.of(loadingCtx!).pop();
      }
      if (context.mounted) {
        context.read<SearchProvider>().removeScan(scan.id);
        context.read<FinderProvider>().removeScan(scan.id);
        SnackbarUtils.showSuccess(context, 'Scan deleted.');
      }
    } catch (e) {
      if (loadingCtx != null && loadingCtx!.mounted) {
        Navigator.of(loadingCtx!).pop();
      }
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Move ──
  static void move(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.moveScan, extra: scan);
  }

  static Future<void> performMove(BuildContext context, ScanModel scan, String? newFolderId) async {
    if (newFolderId == scan.folderId) return;
    
    await context.read<LibraryProvider>().moveScan(scan, newFolderId);
    
    if (context.mounted) {
      final updatedScan = scan.copyWith(
        folderId: newFolderId,
        clearFolderId: newFolderId == null,
      );
      context.read<SearchProvider>().updateScanInMemory(updatedScan);
      
      final finder = context.read<FinderProvider>();
      finder.removeScan(scan.id);
      finder.addScanInMemory(updatedScan);
    }
  }

  // ── Edit Scan ──
  /// Copies all existing pages into the temp dir (with a loading dialog),
  /// then pushes EditScanPageV2. The page receives paths already in temp so
  /// it can treat all images uniformly regardless of whether they were
  /// pre-existing or added during the session.
  static Future<void> edit(BuildContext context, ScanModel scan) async {
    BuildContext? loadingCtx;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        loadingCtx = ctx;
        return const Dialog(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text('Preparing scan…'),
              ],
            ),
          ),
        );
      },
    );

    try {
      await FileUtils.clearTempScannedImages();
      final tempDir = (await FileUtils.tempScannedImagesDir).path;
      final scanDir = await FileUtils.scanDirPath(scan.id);

      final tempImagePaths = <String>[];
      for (final name in scan.pageNamesInOrder) {
        final dest = '$tempDir/$name';
        await File('$scanDir/$name').copy(dest);
        tempImagePaths.add(dest);
      }

      if (loadingCtx != null && loadingCtx!.mounted) {
        Navigator.of(loadingCtx!).pop();
      }
      if (context.mounted) {
        context.push(
          RoutePaths.editScan,
          extra: (scan: scan, imagePaths: tempImagePaths),
        );
      }
    } catch (e) {
      if (loadingCtx != null && loadingCtx!.mounted) {
        Navigator.of(loadingCtx!).pop();
      }
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Sign PDF ──
  static void signPdf(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.signatureSpec, extra: scan);
  }

  // ── Open detail ──
  static void openDetail(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.scanDetail, extra: scan);
  }

  // ── Combined "More" sheet ──
  static void showMoreSheet(
    BuildContext context,
    ScanModel scan, {
    VoidCallback? onRenameOverride,
    VoidCallback? onDeleteOverride,
    VoidCallback? onSetPasswordOverride,
  }) {
    ScanMoreBottomSheet.show(
      context,
      hasPassword: scan.password != null && scan.password!.isNotEmpty,
      onSharePdf: () => sharePdf(context, scan),
      onExportDocument: () => exportDocument(context, scan),
      onSavePdfToDevice: () => savePdfToDevice(context, scan),
      onSaveToGallery: () => saveImagesToGallery(context, scan),
      onEditScan: () => edit(context, scan),
      onRename: onRenameOverride ?? () => rename(context, scan),
      onMove: () => move(context, scan),
      onDelete: onDeleteOverride ?? () => delete(context, scan),
      onSetPassword: onSetPasswordOverride ?? () => setPassword(context, scan),
      onSignPdf: () => signPdf(context, scan),
      onPrintPdf: () => printPdf(context, scan),
      onCombineScans: () => context.push(RoutePaths.combineScans, extra: scan),
      scan: scan,
      onAskAi: () => context.push(RoutePaths.aiChat, extra: scan),
      onOcr: () async {
        await context.read<OcrProvider>().startManualOcr(scan.id);
      },
    );
  }
}
