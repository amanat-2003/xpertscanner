import 'dart:io';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/library/models/scan_model.dart';
import '../constants/app_constants.dart';
import '../error/error_handler.dart';
import '../widgets/bouncy_tap_button.dart';
import '../widgets/drag_handle.dart';
import '../widgets/glass_container.dart';
import '../widgets/pdf_loading_overlay.dart';
import 'file_utils.dart';
import 'isolate_helper.dart';
import 'office_export_generator.dart';

class OfficeExportFlow {
  OfficeExportFlow._();

  static Future<String?> prepare(
    BuildContext context,
    ScanModel scan,
  ) async {
    final scanDirPath = await FileUtils.scanDirPath(scan.id);
    if (!context.mounted) return null;

    final format = await showModalBottomSheet<OfficeExportFormat>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ExportFormatSheet(),
    );
    if (format == null || !context.mounted) return null;

    // Use the OS temp cache directory to avoid bloating persistent storage
    // and wipe any old exports before generating a new one to prevent orphaned files.
    final osTempDir = await getTemporaryDirectory();
    final tempDir = Directory('${osTempDir.path}/${AppConstants.officeExportTempDir}');
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
    await tempDir.create(recursive: true);
    if (!context.mounted) return null;
    
    final statusNotifier = ValueNotifier<String>('Generating ${format.label}...');
    var cancelled = false;
    var overlayShown = false;
    CancellableIsolate<String>? isolate;

    void cancel() {
      cancelled = true;
      if (overlayShown && context.mounted) {
        overlayShown = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
      isolate?.cancel();
      isolate = null;
    }

    try {
      PdfLoadingOverlay.show(
        context,
        onCancel: cancel,
        statusNotifier: statusNotifier,
      );
      overlayShown = true;

      final imagePaths = scan.pageNamesInOrder
          .map((n) => '$scanDirPath/$n')
          .toList();

      // Sanitise filename
      final illegalRun = RegExp(r'[\/\:\*\?"<>\|\x00-\x1F\x7F]+');
      var safeName = scan.scanName.replaceAll(illegalRun, '_');
      safeName = safeName.replaceAll(RegExp(r'^[\s\.]+|[\s\.]+$'), '');
      if (safeName.isEmpty) safeName = 'Scan';

      isolate = await OfficeExportGenerator.generate(
        imagePaths: imagePaths,
        format: format,
        outputDir: tempDir.path,
        baseFilename: safeName,
        isCancelled: () => cancelled,
      );

      if (cancelled || !context.mounted) {
        isolate?.cancel();
        isolate = null;
        return null;
      }

      final result = await isolate!.result;
      isolate = null;

      if (cancelled) return null;
      if (!context.mounted) return null;
      if (!result.isSuccess) {
        ErrorHandler.handle(context, Exception(result.error));
        return null;
      }

      return result.data!;
    } catch (e) {
      if (cancelled) return null;
      if (context.mounted) ErrorHandler.handle(context, e);
      return null;
    } finally {
      if (overlayShown && context.mounted) {
        overlayShown = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
      statusNotifier.dispose();
    }
  }
}

class _ExportFormatSheet extends StatelessWidget {
  const _ExportFormatSheet();

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DragHandle(),
              const SizedBox(height: 8),
              Text('Export Document', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              BouncyTapButton(
                variant: ButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(OfficeExportFormat.word),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.fileText, size: 18),
                    SizedBox(width: 8),
                    Text('Word Document (.docx)'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              BouncyTapButton(
                variant: ButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(OfficeExportFormat.powerpoint),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.presentation, size: 18),
                    SizedBox(width: 8),
                    Text('PowerPoint (.pptx)'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
