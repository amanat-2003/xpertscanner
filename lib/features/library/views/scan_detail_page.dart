import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/isolate_helper.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../core/utils/scan_actions.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../../core/widgets/drag_handle.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/page_indicator.dart';
import '../../../core/widgets/pdf_loading_overlay.dart';
import '../../../core/widgets/pdf_quality_slider.dart';
import '../../../core/widgets/rename_dialog.dart';
import '../models/scan_model.dart';
import '../providers/library_provider.dart';

/// Full-screen scan viewer — the Hero animation destination from [ScanCard].
class ScanDetailPage extends StatefulWidget {
  final ScanModel scan;

  const ScanDetailPage({super.key, required this.scan});

  @override
  State<ScanDetailPage> createState() => _ScanDetailPageState();
}

class _ScanDetailPageState extends State<ScanDetailPage> {
  late final PageController _pageController;
  late ScanModel _currentScan;
  int _currentPage = 0;
  String? _scanDirPath;
  bool _isSharingPdf = false;
  CancellableIsolate<String>? _pdfIsolate;
  bool _cancelledByUser = false;

  @override
  void initState() {
    super.initState();
    _currentScan = widget.scan;
    _pageController = PageController();
    _resolvePath();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _resolvePath() async {
    final dir = await FileUtils.scanDirPath(_currentScan.id);
    if (mounted) {
      setState(() => _scanDirPath = dir);
    }
  }

  Future<void> _renameScan() async {
    final newName = await RenameDialog.show(context, _currentScan.scanName);
    if (newName == null || newName == _currentScan.scanName || !mounted) return;
    try {
      await context.read<LibraryProvider>().renameScan(_currentScan, newName);
      if (mounted) {
        setState(() => _currentScan = _currentScan.copyWith(scanName: newName));
        SnackbarUtils.showSuccess(context, 'Scan renamed.');
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  // ── Share PDF with quality picker ──

  static PdfQuality? _qualityFromFilename(String? filename) {
    if (filename == null) return null;
    if (filename.contains('_original')) return PdfQuality.max;
    if (filename.contains('_compressed_min')) return PdfQuality.min;
    if (filename.contains('_compressed_low')) return PdfQuality.low;
    if (filename.contains('_compressed_high')) return PdfQuality.high;
    return null;
  }

  Future<void> _showSharePdfSheet() async {
    if (_scanDirPath == null) return;
    final currentQuality = _qualityFromFilename(_currentScan.pdfFilename);
    final quality = await showModalBottomSheet<PdfQuality>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _ShareQualitySheet(initialQuality: currentQuality ?? PdfQuality.high),
    );
    if (quality == null || !mounted) return;
    await _doSharePdf(quality);
  }

  Future<void> _doSharePdf(PdfQuality quality) async {
    if (await _tryShareExistingPdf(quality)) return;

    if (!mounted) return;
    _cancelledByUser = false;
    final statusNotifier = ValueNotifier<String>('');
    setState(() => _isSharingPdf = true);

    PdfLoadingOverlay.show(
      context,
      onCancel: () {
        _cancelledByUser = true;
        _pdfIsolate?.cancel();
      },
      status: statusNotifier,
    );

    try {
      final newPath = await _generateNewPdf(quality, statusNotifier);
      if (!mounted) return;

      await _deleteOldPdfAndUpdateScanWithNewPdf(newPath);

      if (!mounted) return;
      HapticFeedback.lightImpact();
      await Share.shareXFiles([XFile(newPath)]);
    } catch (e) {
      if (mounted && !_cancelledByUser) ErrorHandler.handle(context, e);
    } finally {
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
      statusNotifier.dispose();
      _pdfIsolate = null;
      _cancelledByUser = false;
      if (mounted) setState(() => _isSharingPdf = false);
    }
  }

  Future<bool> _tryShareExistingPdf(PdfQuality quality) async {
    final currentQuality = _qualityFromFilename(_currentScan.pdfFilename);
    if (currentQuality == quality && _currentScan.pdfFilename != null) {
      final pdfPath = '$_scanDirPath/pdf/${_currentScan.pdfFilename}';
      if (File(pdfPath).existsSync()) {
        HapticFeedback.lightImpact();
        await Share.shareXFiles([XFile(pdfPath)]);
        return true;
      }
    }
    return false;
  }

  Future<String> _generateNewPdf(
    PdfQuality quality,
    ValueNotifier<String> statusNotifier,
  ) async {
    final scanDir = _scanDirPath!;
    final imagePaths = _currentScan.pageNamesInOrder
        .map((n) => '$scanDir/$n')
        .toList();

    final isolate = await PdfGenerator.generate(
      imagePaths: imagePaths,
      quality: quality,
      outputDir: scanDir,
      statusNotifier: statusNotifier,
      isCancelled: () => _cancelledByUser,
    );

    // Guard: cancel may have fired between generate() returning and storing
    // the handle. Kill the isolate immediately if so.
    if (_cancelledByUser) {
      isolate.cancel();
      throw Exception('cancelled');
    }

    _pdfIsolate = isolate;
    final result = await _pdfIsolate!.result;
    if (!result.isSuccess) throw Exception(result.error);
    return result.data!;
  }

  Future<void> _deleteOldPdfAndUpdateScanWithNewPdf(String newPath) async {
    final newFilename = newPath.split('/').last;

    // Delete the old PDF if it differs from the new one.
    if (_currentScan.pdfFilename != null &&
        _currentScan.pdfFilename != newFilename) {
      final oldFile = File('$_scanDirPath/pdf/${_currentScan.pdfFilename}');
      if (oldFile.existsSync()) oldFile.deleteSync();
    }

    // Persist new filename and update local state.
    final updated = _currentScan.copyWith(pdfFilename: newFilename);
    await context.read<LibraryProvider>().updateScan(updated);
    if (mounted) setState(() => _currentScan = updated);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : AppColors.background;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final pageCount = _currentScan.pageNamesInOrder.length;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: BouncyTap(
          onTap: () => Navigator.of(context).pop(),
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(LucideIcons.arrowLeft),
          ),
        ),
        // Tapping the title triggers inline rename.
        title: GestureDetector(
          onTap: _renameScan,
          child: Text(
            _currentScan.scanName,
            style: context.textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          BouncyTap(
            onTap: () => ScanActions.showMoreSheet(context, _currentScan),
            child: const Padding(
              padding: EdgeInsets.only(left: 8, right: 12, top: 8, bottom: 8),
              child: Icon(LucideIcons.moreVertical),
            ),
          ),
        ],
      ),

      body: SafeArea(
        top: false,
        child: _scanDirPath == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // ── Page viewer ──
                  Expanded(
                    child: Hero(
                      tag: 'scan-card-${_currentScan.id}',
                      // Material(transparency) prevents yellow text underlines
                      // during the Hero flight animation.
                      child: Material(
                        type: MaterialType.transparency,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: pageCount,
                          onPageChanged: (i) =>
                              setState(() => _currentPage = i),
                          itemBuilder: (_, i) {
                            final imagePath =
                                '$_scanDirPath/${_currentScan.pageNamesInOrder[i]}';
                            final file = File(imagePath);
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: file.existsSync()
                                    ? Image.file(file, fit: BoxFit.contain)
                                    : Center(
                                        child: Icon(
                                          LucideIcons.imageOff,
                                          size: 64,
                                          color: isDark
                                              ? AppColors.darkTextHint
                                              : AppColors.textHint,
                                        ),
                                      ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // ── Page indicator ──
                  if (pageCount > 1) ...[
                    const SizedBox(height: 8),
                    PageIndicator(count: pageCount, currentIndex: _currentPage),
                  ],

                  // ── Action bar ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: BouncyTap(
                            onTap: (_isSharingPdf || _scanDirPath == null)
                                ? null
                                : _showSharePdfSheet,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                border: Border.all(color: accentColor),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: _isSharingPdf
                                  ? Center(
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: accentColor,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              LucideIcons.share2,
                                              size: 18,
                                              color: accentColor,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Share PDF',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: accentColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _qualityFromFilename(
                                                _currentScan.pdfFilename,
                                              )?.label ??
                                              'Default · High',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: accentColor.withValues(
                                              alpha: 0.65,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: BouncyTap(
                            onTap: () => ScanActions.saveImagesToGallery(
                              context,
                              _currentScan,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: accentColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    LucideIcons.download,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Save Images',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ── Share PDF quality bottom sheet ──

class _ShareQualitySheet extends StatefulWidget {
  final PdfQuality initialQuality;
  const _ShareQualitySheet({required this.initialQuality});

  @override
  State<_ShareQualitySheet> createState() => _ShareQualitySheetState();
}

class _ShareQualitySheetState extends State<_ShareQualitySheet> {
  late PdfQuality _quality;

  @override
  void initState() {
    super.initState();
    _quality = widget.initialQuality;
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
              Text('Share PDF', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              PdfQualitySlider(
                value: _quality,
                onChanged: (q) => setState(() => _quality = q),
              ),
              const SizedBox(height: 20),
              BouncyTapButton(
                variant: ButtonVariant.primary,
                onPressed: () => Navigator.of(context).pop(_quality),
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
