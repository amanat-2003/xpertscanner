import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/scan_actions.dart';
import '../../../core/widgets/delete_confirmation_dialog.dart';
import '../models/scan_model.dart';
import '../providers/library_provider.dart';

/// Scan-detail-specific overrides for the shared More sheet.
///
/// Rename must update local page state (passed in as [renameScan]).
/// Delete must pop the page immediately so the user can't interact with
/// stale data while the async delete is in-flight.
class ScanDetailPageActions {
  ScanDetailPageActions._();

  static void showMoreSheet(
    BuildContext context,
    ScanModel scan,
    VoidCallback renameScan,
  ) {
    ScanActions.showMoreSheet(
      context,
      scan,
      onRenameOverride: renameScan,
      onDeleteOverride: () => _popAndDelete(context, scan),
      onSetPasswordOverride: () => _setAndPopPassword(context, scan),
    );
  }

  static Future<void> _popAndDelete(BuildContext context, ScanModel scan) async {
    final confirmed = await DeleteConfirmationDialog.show(context);
    if (!confirmed || !context.mounted) return;

    // Capture before pop — context is invalid after Navigator.pop().
    final provider = context.read<LibraryProvider>();
    final messenger = ScaffoldMessenger.of(context);

    Navigator.of(context).pop();

    try {
      await provider.deleteScan(scan);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  static Future<void> _setAndPopPassword(BuildContext context, ScanModel scan) async {
    // 1. Show the password dialog and save the result
    final success = await ScanActions.setPassword(context, scan);

    // 2. Only pop the scan detail page if the password was actually updated (and context is still valid)
    if (success && context.mounted) {
      Navigator.of(context).pop();
    }
  }
}
