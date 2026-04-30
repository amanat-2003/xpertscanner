import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../constants/route_paths.dart';
import '../error/error_handler.dart';
import '../models/scan_model.dart';
import '../utils/file_utils.dart';
import '../utils/permission_utils.dart';
import '../utils/snackbar_utils.dart';
import '../widgets/scan_actions/delete_confirmation_dialog.dart';
import '../widgets/scan_actions/rename_dialog.dart';
import '../widgets/scan_actions/save_to_gallery_dialog.dart';
import '../widgets/scan_actions/scan_more_bottom_sheet.dart';
import '../../features/library/providers/library_provider.dart';

/// Single source of truth for every "scan action" the UI exposes.
///
/// Lives in `core/services/` per AI_GUIDELINES §5.2: this logic is
/// invoked from Library, Finder, Folder View, and Scan Detail — i.e.
/// cross-feature. Callers pass a [BuildContext] and a [ScanModel];
/// the service handles dialogs, snackbars, and provider calls.
///
/// All methods return `Future<bool>` indicating whether the action
/// completed successfully (so callers can refresh listings / pop pages).
class ScanActionsService {
  ScanActionsService._();

  /// Share the saved PDF via the platform share sheet.
  static Future<bool> share(BuildContext context, ScanModel scan) async {
    HapticFeedback.lightImpact();
    try {
      if (scan.pdfFilename == null) {
        SnackbarUtils.showError(context, 'No PDF found for this scan.');
        return false;
      }
      final appDoc = await FileUtils.appDocDir;
      final pdfPath = '${appDoc.path}/${scan.scanPath}/pdf/${scan.pdfFilename}';
      final file = File(pdfPath);
      if (!file.existsSync()) {
        if (context.mounted) {
          SnackbarUtils.showError(context, 'PDF file not found.');
        }
        return false;
      }
      await Share.shareXFiles([XFile(pdfPath)]);
      return true;
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
      return false;
    }
  }

  /// Prompt user to pick pages then save them to device gallery.
  static Future<bool> saveToGallery(
    BuildContext context,
    ScanModel scan,
  ) async {
    final indices = await SaveToGalleryDialog.show(context, scan.noOfPages);
    if (indices == null || indices.isEmpty || !context.mounted) return false;

    final hasPermission = await PermissionUtils.requestPhotos(context);
    if (!hasPermission || !context.mounted) return false;

    try {
      final appDoc = await FileUtils.appDocDir;
      final scanDir = '${appDoc.path}/${scan.scanPath}';
      for (final i in indices) {
        if (i < scan.pageNamesInOrder.length) {
          await Gal.putImage('$scanDir/${scan.pageNamesInOrder[i]}');
        }
      }
      if (context.mounted) {
        HapticFeedback.mediumImpact();
        SnackbarUtils.showSuccess(
          context,
          '${indices.length} image(s) saved to gallery.',
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
      return false;
    }
  }

  /// Show rename sheet → persist new name via [LibraryProvider].
  static Future<bool> rename(BuildContext context, ScanModel scan) async {
    final newName = await RenameDialog.show(context, scan.scanName);
    if (newName == null || newName == scan.scanName || !context.mounted) {
      return false;
    }
    try {
      await context.read<LibraryProvider>().renameScan(scan.id, newName);
      if (context.mounted) {
        SnackbarUtils.showSuccess(context, 'Scan renamed.');
      }
      return true;
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
      return false;
    }
  }

  /// Show confirmation sheet → delete scan from disk + Supabase.
  static Future<bool> delete(BuildContext context, ScanModel scan) async {
    final confirmed = await DeleteConfirmationDialog.show(context);
    if (!confirmed || !context.mounted) return false;
    try {
      await context.read<LibraryProvider>().deleteScan(scan);
      if (context.mounted) {
        SnackbarUtils.showSuccess(context, 'Scan deleted.');
      }
      return true;
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
      return false;
    }
  }

  /// Push the Move Scan page (lives in core/widgets/scan_actions).
  static void move(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.moveScan, extra: scan);
  }

  /// Push the Edit Scan page preloaded with the given scan.
  static void editScan(BuildContext context, ScanModel scan) {
    context.push(RoutePaths.editScan, extra: scan);
  }

  /// Bottom sheet exposing every action above. Used by Library card,
  /// Finder long-press, Folder View long-press, and Scan Detail "More".
  static Future<void> openMoreSheet(
    BuildContext context,
    ScanModel scan,
  ) async {
    return ScanMoreBottomSheet.show(
      context,
      onSharePdf: () => share(context, scan),
      onSaveToGallery: () => saveToGallery(context, scan),
      onEditScan: () => editScan(context, scan),
      onRename: () => rename(context, scan),
      onMove: () => move(context, scan),
      onDelete: () => delete(context, scan),
    );
  }
}
