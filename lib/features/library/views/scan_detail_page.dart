import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/scan_actions.dart';
import '../utils/scan_detail_page_actions.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../onboarding/providers/tutorial_provider.dart';
import '../../onboarding/views/widgets/tutorial_highlight.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/page_indicator.dart';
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
  bool _isZoomed = false;
  int _pointerCount = 0;
  String? _scanDirPath;
  final ValueNotifier<int> _resetZoomNotifier = ValueNotifier<int>(0);

  void _setZoomed(bool zoomed) {
    if (_isZoomed == zoomed) return;
    setState(() => _isZoomed = zoomed);
  }

  @override
  void initState() {
    super.initState();
    _currentScan = widget.scan;
    _pageController = PageController();
    _resolvePath();
  }

  @override
  void dispose() {
    _resetZoomNotifier.dispose();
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

    return PopScope(
      canPop: !_isZoomed,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isZoomed) {
          _resetZoomNotifier.value++;
        }
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: bgColor,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: IgnorePointer(
          ignoring: _isZoomed,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: _isZoomed ? 0.0 : 1.0,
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
                  TutorialHighlight(
                    targetTask: TutorialTask.ocr,
                    child: TutorialHighlight(
                      targetTask: TutorialTask.setPassword,
                      child: TutorialHighlight(
                        targetTask: TutorialTask.askAi,
                        child: BouncyTap(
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
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ),

      body: SafeArea(
        top: false,
        child: _scanDirPath == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  Column(
                    children: [
                      // ── Page viewer ──
                  Expanded(
                    child: Hero(
                      tag: 'scan-card-${_currentScan.id}',
                      // Material(transparency) prevents yellow text underlines
                      // during the Hero flight animation.
                      child: Material(
                        type: MaterialType.transparency,
                        child: Listener(
                          onPointerDown: (_) {
                            _pointerCount++;
                            if (_pointerCount >= 2 && !_isZoomed) {
                              _setZoomed(true);
                            }
                          },
                          onPointerUp: (_) => _pointerCount--,
                          onPointerCancel: (_) => _pointerCount--,
                          child: PageView.builder(
                            controller: _pageController,
                            physics: _isZoomed
                                ? const NeverScrollableScrollPhysics()
                                : null,
                            itemCount: pageCount,
                            onPageChanged: (i) {
                              setState(() => _currentPage = i);
                              _setZoomed(false);
                            },
                            itemBuilder: (_, i) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Stack(
                                  children: [
                                      _ZoomableImage(
                                        imagePath:
                                            '$_scanDirPath/${_currentScan.pageNamesInOrder[i]}',
                                        isDark: isDark,
                                        resetNotifier: _resetZoomNotifier,
                                        onSingleTap: (isAtDefaultScale) {
                                          if (!_isZoomed) {
                                            _setZoomed(true);
                                          } else if (isAtDefaultScale) {
                                            _setZoomed(false);
                                          }
                                        },
                                        onZoomChanged: (zoomed) => _setZoomed(zoomed),
                                      ),
                                      Positioned(
                                        bottom: 12,
                                        right: 12,
                                        child: IgnorePointer(
                                          ignoring: _isZoomed,
                                          child: AnimatedOpacity(
                                            duration: const Duration(milliseconds: 200),
                                            opacity: _isZoomed ? 0.0 : 1.0,
                                            child: BouncyTap(
                                        onTap: () => _showOcrText(
                                          context,
                                          _currentScan.id,
                                          _currentScan.pageNamesInOrder[i],
                                          isDark,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: (isDark
                                                    ? AppColors.darkSurface
                                                    : AppColors.surface)
                                                .withValues(alpha: 0.8),
                                            borderRadius: BorderRadius.circular(12),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.1),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            LucideIcons.text,
                                            size: 20,
                                            color: accentColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                  // ── Action bar & Page Indicator ──
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: _isZoomed
                        ? const SizedBox(width: double.infinity, height: 0)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (pageCount > 1) ...[
                                const SizedBox(height: 8),
                                PageIndicator(
                                  count: pageCount,
                                  currentIndex: _currentPage,
                                  onPageSelected: (index, isDragging) {
                                    if (isDragging) {
                                      _pageController.jumpToPage(index);
                                    } else {
                                      _pageController.animateToPage(
                                        index,
                                        duration: const Duration(milliseconds: 300),
                                        curve: Curves.easeInOut,
                                      );
                                    }
                                  },
                                ),
                              ],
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
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 14),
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
                ],
              ),
              
              // ── Top Right Reset Zoom Button ──
              Positioned(
                top: MediaQuery.of(context).padding.top + 16,
                right: 16,
                child: IgnorePointer(
                  ignoring: !_isZoomed,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _isZoomed ? 1.0 : 0.0,
                    child: BouncyTap(
                      onTap: () {
                        _resetZoomNotifier.value++;
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.darkSurface : AppColors.surface)
                              .withValues(alpha: 0.8),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          LucideIcons.minimize,
                          size: 24,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showOcrText(
    BuildContext context,
    String scanId,
    String imageName,
    bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.2), // Light barrier
      builder: (context) => _OcrTextBottomSheet(
        scanId: scanId,
        imageName: imageName,
        isDark: isDark,
      ),
    );
  }
}



class _ZoomableImage extends StatefulWidget {
  final String imagePath;
  final bool isDark;
  final ValueNotifier<int> resetNotifier;
  final ValueChanged<bool>? onSingleTap;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomableImage({
    required this.imagePath,
    required this.isDark,
    required this.resetNotifier,
    this.onSingleTap,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage>
    with SingleTickerProviderStateMixin {
  final _controller = TransformationController();
  late AnimationController _animationController;
  Animation<Matrix4>? _zoomAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _animationController.addListener(() {
      if (_zoomAnimation != null) {
        _controller.value = _zoomAnimation!.value;
      }
    });
    widget.resetNotifier.addListener(_onReset);
  }

  @override
  void didUpdateWidget(_ZoomableImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetNotifier != widget.resetNotifier) {
      oldWidget.resetNotifier.removeListener(_onReset);
      widget.resetNotifier.addListener(_onReset);
    }
  }

  @override
  void dispose() {
    widget.resetNotifier.removeListener(_onReset);
    _animationController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onReset() {
    _zoomAnimation = Matrix4Tween(
      begin: _controller.value,
      end: Matrix4.identity(),
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));
    _animationController.forward(from: 0).then((_) {
      widget.onZoomChanged(false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final file = File(widget.imagePath);
    final int cacheWidth = (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(AppConstants.minViewerCacheWidth, AppConstants.maxViewerCacheWidth);
    return GestureDetector(
      onTap: () => widget.onSingleTap?.call(_controller.value.getMaxScaleOnAxis() <= 1.01),
      child: InteractiveViewer(
        transformationController: _controller,
        minScale: 1.0,
        maxScale: 4.0,
        onInteractionUpdate: (_) =>
            widget.onZoomChanged(_controller.value.getMaxScaleOnAxis() > 1.01),
        onInteractionEnd: (_) =>
            widget.onZoomChanged(_controller.value.getMaxScaleOnAxis() > 1.01),
        child: Center(
          child: Image.file(
            file,
            fit: BoxFit.contain,
            cacheWidth: cacheWidth,
            errorBuilder: (context, error, stackTrace) => Icon(
              LucideIcons.imageOff,
              size: 64,
              color: widget.isDark
                  ? AppColors.darkTextHint
                  : AppColors.textHint,
            ),
          ),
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

class _OcrTextBottomSheet extends StatefulWidget {
  final String scanId;
  final String imageName;
  final bool isDark;

  const _OcrTextBottomSheet({
    required this.scanId,
    required this.imageName,
    required this.isDark,
  });

  @override
  State<_OcrTextBottomSheet> createState() => _OcrTextBottomSheetState();
}

class _OcrTextBottomSheetState extends State<_OcrTextBottomSheet> {
  late Future<String?> _textFuture;

  @override
  void initState() {
    super.initState();
    _textFuture = context.read<LibraryProvider>().fetchOcrText(widget.scanId, widget.imageName);
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: widget.isDark ? AppColors.darkSurface : AppColors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 20,
                ),
              ],
            ),
            child: FutureBuilder<String?>(
              future: _textFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error loading text.',
                      style: context.textTheme.bodyLarge,
                    ),
                  );
                } else if (snapshot.data == null || snapshot.data!.trim().isEmpty) {
                  return Center(
                    child: Text(
                      'No text found for this page.',
                      style: context.textTheme.bodyLarge,
                    ),
                  );
                }

                final textToCopy = snapshot.data!;

                return ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.only(bottom: 40),
                  children: [
                    // Drag Handle & Copy Button Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              icon: const Icon(LucideIcons.x),
                              onPressed: () => Navigator.pop(context),
                              tooltip: 'Close',
                            ),
                          ),
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: widget.isDark
                                  ? Colors.white.withValues(alpha: 0.2)
                                  : Colors.black.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: textToCopy));
                                SnackbarUtils.showSuccess(context, 'Text copied to clipboard');
                              },
                              icon: const Icon(LucideIcons.copy, size: 18),
                              label: const Text('Copy All'),
                              style: TextButton.styleFrom(
                                foregroundColor: widget.isDark ? AppColors.accentBlue : AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: SelectableText(
                        textToCopy,
                        style: context.textTheme.bodyLarge?.copyWith(
                          fontSize: 16,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
