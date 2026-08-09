import 'dart:io';

import 'package:ares_defence_labs_lock_smith_pdf/ares_defence_labs_lock_smith_pdf.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../features/library/models/scan_model.dart';
import '../../features/library/providers/library_provider.dart';
import '../error/error_handler.dart';
import '../widgets/bouncy_tap_button.dart';
import '../widgets/drag_handle.dart';
import '../widgets/glass_container.dart';
import '../widgets/pdf_loading_overlay.dart';
import '../widgets/pdf_quality_slider.dart';
import 'file_utils.dart';
import 'isolate_helper.dart';
import 'pdf_generator.dart';

/// Function signature for the PDF generator that [PdfExportFlow.prepare]
/// invokes. Injected so widget tests can swap in a fake handle without
/// spawning real isolates.
typedef PdfGenerateFn =
    Future<CancellableIsolate<String>> Function({
      required List<String> imagePaths,
      required PdfQuality quality,
      required PdfPageSizeFormat pageSizeFormat,
      required String outputDir,
      void Function(int done, int total)? onCompressionProgress,
      bool Function()? isCancelled,
    });

/// Shared rich PDF-export pipeline used by every Share PDF entry point in
/// the app (Scan Detail action bar and any scan More menu).
///
/// [prepare] is the single public entry point. It runs the full pipeline:
///
///   1. Show the **PDF Quality** picker (pre-selected to the scan's current
///      quality, or [PdfQuality.high] if none yet).
///   2. Fast path: if the scan already has a PDF at the chosen quality, return
///      its absolute path immediately with no overlay.
///   3. Slow path: show the **PDF Generation Overlay** with a [Cancellable
///      Isolate] handle, run the Compression Phase + Assembly Phase, persist
///      the new filename through [LibraryProvider], and return the absolute
///      path to the generated PDF.
///
/// All ephemeral state — the status [ValueNotifier], the cancel flag, the
/// [CancellableIsolate] handle, and the overlay's [Navigator] entry — is
/// owned locally to a single invocation and torn down before [prepare]
/// returns.
///
/// Returns the absolute path to a PDF on disk, or `null` if the user
/// cancelled (at any phase) or the generator failed (errors are already
/// surfaced via [ErrorHandler]).
class PdfExportFlow {
  PdfExportFlow._();

  /// Run the rich PDF-export pipeline. See class docs.
  ///
  /// [pdfGenerator] defaults to [PdfGenerator.generate]; tests pass a fake.
  static Future<String?> prepare(
    BuildContext context,
    ScanModel scan, {
    PdfGenerateFn? pdfGenerator,
  }) async {
    final generator = pdfGenerator ?? PdfGenerator.generate;

    final scanDirPath = await FileUtils.scanDirPath(scan.id);
    if (!context.mounted) return null;

    final currentQuality = scan.pdfQualityLevel != null
        ? PdfQuality.values.cast<PdfQuality?>().firstWhere(
            (q) => q!.label.toLowerCase() == scan.pdfQualityLevel!.toLowerCase(),
            orElse: () => null,
          )
        : null;
    final currentSizeFormat = PdfPageSizeFormatX.fromLabel(scan.pdfPageSize);

    final exportConfig = await showModalBottomSheet<_PdfExportResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ShareQualitySheet(
        initialQuality: currentQuality ?? PdfQuality.high,
        initialSizeFormat: currentSizeFormat,
      ),
    );
    if (exportConfig == null || !context.mounted) return null;

    final quality = exportConfig.quality;
    final pageSizeFormat = exportConfig.sizeFormat;

    // Fast path: reuse existing PDF at the chosen quality and size.
    if (currentQuality == quality &&
        currentSizeFormat == pageSizeFormat &&
        scan.pdfQualityLevel != null &&
        scan.pdfPageSize != null) {
      final pdfPath = '$scanDirPath/pdf/${PdfGenerator.buildPdfFilename(quality, pageSizeFormat)}';
      if (await File(pdfPath).exists()) return pdfPath;
    }

    if (!context.mounted) return null;

    // Slow path: generate.
    final statusNotifier = ValueNotifier<String>('Generating PDF...');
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

      try {
        isolate = await generator(
          imagePaths: imagePaths,
          quality: quality,
          pageSizeFormat: pageSizeFormat,
          outputDir: scanDirPath,
          onCompressionProgress: (done, total) =>
              statusNotifier.value = 'Compressing images ($done / $total)',
          isCancelled: () => cancelled,
        );
      } on StateError {
        // Compression-phase cancel — PdfGenerator throws StateError to bail
        // before spawning the isolate. Treat as silent cancellation.
        return null;
      }

      if (cancelled || !context.mounted) {
        isolate?.cancel();
        isolate = null;
        return null;
      }
      statusNotifier.value = 'Generating PDF…';

      final result = await isolate!.result;
      isolate = null;

      if (cancelled) return null;
      if (!context.mounted) return null;
      if (!result.isSuccess) {
        ErrorHandler.handle(context, Exception(result.error));
        return null;
      }

      final newPath = result.data!;
      
      if (scan.password != null && scan.password!.isNotEmpty) {
        statusNotifier.value = 'Encrypting PDF…';
        final encryptedPath = newPath.replaceAll('.pdf', '_encrypted.pdf');
        await AresDefenceLabsLocksmithPdf.protectPdf(
          inputPath: newPath,
          outputPath: encryptedPath,
          password: scan.password!,
        );
        final oldFile = File(newPath);
        if (await oldFile.exists()) await oldFile.delete();
        await File(encryptedPath).rename(newPath);
      }

      if (!context.mounted) return null;
      await _deleteOldPdfAndPersist(context, scan, scanDirPath, newPath, quality, pageSizeFormat);
      if (!context.mounted) return null;
      return newPath;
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

  static Future<void> _deleteOldPdfAndPersist(
    BuildContext context,
    ScanModel scan,
    String scanDirPath,
    String newPath,
    PdfQuality newQuality,
    PdfPageSizeFormat newSizeFormat,
  ) async {
    final pdfDir = Directory('$scanDirPath/pdf');
    if (await pdfDir.exists()) {
      await for (var file in pdfDir.list(followLinks: false)) {
        if (file.path != newPath) {
          try {
            await file.delete();
          } catch (_) {}
        }
      }
    }

    final updated = scan.copyWith(
      pdfQualityLevel: newQuality.label.toLowerCase(),
      pdfPageSize: newSizeFormat.label,
    );
    if (!context.mounted) return;
    await context.read<LibraryProvider>().updateScan(updated);
  }



  /// Sanitise a user-facing Scan name into a filesystem-safe basename for
  /// the system save dialog's pre-filled filename field. Strips the
  /// Windows/cross-platform illegal characters (`/`, `:`, `*`, `?`, `"`,
  /// `<`, `>`, `|`, control chars), collapsing each run into a single `_`.
  /// Trims leading/trailing spaces and dots, caps the result at 200
  /// Unicode codepoints (so a surrogate pair near the boundary is never
  /// split), and returns `"Scan"` when the input sanitises to empty.
  static String sanitizeFilenameForSave(String input) {
    final illegalRun = RegExp(r'[\/\:\*\?"<>\|\x00-\x1F\x7F]+');
    var s = input.replaceAll(illegalRun, '_');
    s = s.replaceAll(RegExp(r'^[\s\.]+|[\s\.]+$'), '');
    final runes = s.runes.toList();
    if (runes.length > 200) {
      s = String.fromCharCodes(runes.take(200));
    }
    if (s.isEmpty) return 'Scan';
    return s;
  }
}

class _PdfExportResult {
  final PdfQuality quality;
  final PdfPageSizeFormat sizeFormat;
  const _PdfExportResult(this.quality, this.sizeFormat);
}

class _ShareQualitySheet extends StatefulWidget {
  final PdfQuality initialQuality;
  final PdfPageSizeFormat initialSizeFormat;
  const _ShareQualitySheet({
    required this.initialQuality,
    required this.initialSizeFormat,
  });

  @override
  State<_ShareQualitySheet> createState() => _ShareQualitySheetState();
}

class _ShareQualitySheetState extends State<_ShareQualitySheet> {
  late PdfQuality _quality;
  late PdfPageSizeFormat _sizeFormat;

  @override
  void initState() {
    super.initState();
    _quality = widget.initialQuality;
    _sizeFormat = widget.initialSizeFormat;
  }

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
              Text('Export PDF', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              Text('Image Quality', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              PdfQualitySlider(
                value: _quality,
                onChanged: (q) => setState(() => _quality = q),
              ),
              const SizedBox(height: 24),
              Text('Page Size', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              _PdfPageSizeSelector(
                value: _sizeFormat,
                onChanged: (f) => setState(() => _sizeFormat = f),
              ),
              const SizedBox(height: 32),
              BouncyTapButton(
                variant: ButtonVariant.primary,
                onPressed: () => Navigator.of(context).pop(_PdfExportResult(_quality, _sizeFormat)),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.share2, size: 18),
                    SizedBox(width: 8),
                    Text('Share'),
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

class _PdfPageSizeSelector extends StatelessWidget {
  final PdfPageSizeFormat value;
  final ValueChanged<PdfPageSizeFormat> onChanged;

  const _PdfPageSizeSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: PdfPageSizeFormat.values.map((format) {
          final isSelected = value == format;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(format),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? theme.colorScheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: theme.colorScheme.primary.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    format.displayName,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
