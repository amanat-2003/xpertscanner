import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/scan_actions.dart';
import '../utils/scan_detail_page_actions.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/page_indicator.dart';
import '../../../core/widgets/rename_dialog.dart';
import '../models/scan_model.dart';
import '../providers/library_provider.dart';
import '../providers/ocr_provider.dart';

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
  bool _isZoomed = false;
  String? _scanDirPath;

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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : AppColors.background;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final pageCount = _currentScan.pageNamesInOrder.length;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: bgColor,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              // Semi-transparent tint so the blur scrim stays readable
              // over any page background (white or black scanned pages).
              color: (isDark ? AppColors.darkSurface : AppColors.surface)
                  .withValues(alpha: 0.6),
              child: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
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
                    onTap: () => ScanDetailPageActions.showMoreSheet(
                      context,
                      _currentScan,
                      _renameScan,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.only(
                        left: 8,
                        right: 12,
                        top: 8,
                        bottom: 8,
                      ),
                      child: Icon(LucideIcons.moreVertical),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
                          physics: _isZoomed
                              ? const NeverScrollableScrollPhysics()
                              : null,
                          itemCount: pageCount,
                          onPageChanged: (i) => setState(() {
                            _currentPage = i;
                            _isZoomed = false;
                          }),
                          itemBuilder: (_, i) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: _ZoomableImage(
                                  imagePath:
                                      '$_scanDirPath/${_currentScan.pageNamesInOrder[i]}',
                                  isDark: isDark,
                                  onZoomChanged: (zoomed) =>
                                      setState(() => _isZoomed = zoomed),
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

                  // ── OCR Action bar ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Consumer<OcrProvider>(
                      builder: (context, ocr, _) {
                        final isProcessingThis = ocr.processingScanId == _currentScan.id;
                        final lastOcrAt = _currentScan.lastOcrAt;

                        String buttonText;
                        if (isProcessingThis) {
                          buttonText = 'Extracting... ${ocr.currentProgress}/${ocr.totalPages}';
                        } else if (lastOcrAt == null) {
                          buttonText = 'Start OCR';
                        } else {
                          buttonText = 'OCR Again';
                        }

                        return BouncyTap(
                          onTap: isProcessingThis
                              ? () {} // Disabled while processing
                              : () async {
                                  await context.read<OcrProvider>().startManualOcr(_currentScan.id);
                                },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: isProcessingThis ? Colors.grey.withValues(alpha: 0.3) : accentColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: isProcessingThis ? Colors.transparent : accentColor.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (isProcessingThis)
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                else
                                  Icon(LucideIcons.fileText, size: 18, color: accentColor),
                                const SizedBox(width: 8),
                                Text(
                                  buttonText,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isProcessingThis ? (isDark ? Colors.white70 : Colors.black54) : accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // ── Action bar ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SharePdfButton(
                            scan: _currentScan,
                            accentColor: accentColor,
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

class _ZoomableImage extends StatefulWidget {
  final String imagePath;
  final bool isDark;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomableImage({
    required this.imagePath,
    required this.isDark,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  final _controller = TransformationController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = File(widget.imagePath);
    return InteractiveViewer(
      transformationController: _controller,
      minScale: 1.0,
      maxScale: 4.0,
      onInteractionUpdate: (_) =>
          widget.onZoomChanged(_controller.value.getMaxScaleOnAxis() > 1.01),
      onInteractionEnd: (_) =>
          widget.onZoomChanged(_controller.value.getMaxScaleOnAxis() > 1.01),
      child: file.existsSync()
          ? Image.file(file, fit: BoxFit.contain)
          : Center(
              child: Icon(
                LucideIcons.imageOff,
                size: 64,
                color: widget.isDark
                    ? AppColors.darkTextHint
                    : AppColors.textHint,
              ),
            ),
    );
  }
}

class _SharePdfButton extends StatelessWidget {
  final ScanModel scan;
  final Color accentColor;

  const _SharePdfButton({required this.scan, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    // Re-resolve the scan from LibraryProvider so a regeneration elsewhere
    // (e.g. via the More menu) refreshes the subtitle here too.
    final library = context.watch<LibraryProvider>();
    final liveScan = library.scans.firstWhere(
      (s) => s.id == scan.id,
      orElse: () => scan,
    );
    final label = liveScan.pdfQualityLevel != null
        ? liveScan.pdfQualityLevel![0].toUpperCase() +
              liveScan.pdfQualityLevel!.substring(1).toLowerCase()
        : null;

    return BouncyTap(
      onTap: () => ScanActions.sharePdf(context, liveScan),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: accentColor),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.share2, size: 18, color: accentColor),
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
              label ?? 'Default · High',
              style: TextStyle(
                fontSize: 11,
                color: accentColor.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
