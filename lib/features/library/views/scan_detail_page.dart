import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/permission_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../onboarding/views/widgets/onboarding_indicator.dart';
import '../models/scan_model.dart';

/// Full-screen scan viewer — the Hero animation destination from [ScanCard].
class ScanDetailPage extends StatefulWidget {
  final ScanModel scan;

  const ScanDetailPage({super.key, required this.scan});

  @override
  State<ScanDetailPage> createState() => _ScanDetailPageState();
}

class _ScanDetailPageState extends State<ScanDetailPage> {
  late final PageController _pageController;
  int _currentPage = 0;
  String? _scanDirPath;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _resolvePath();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _resolvePath() async {
    final appDoc = await FileUtils.appDocDir;
    if (mounted) {
      setState(() {
        _scanDirPath = '${appDoc.path}/${widget.scan.scanPath}';
      });
    }
  }

  Future<void> _sharePdf() async {
    HapticFeedback.lightImpact();
    try {
      if (widget.scan.pdfFilename == null) {
        SnackbarUtils.showError(context, 'No PDF found for this scan.');
        return;
      }
      final appDoc = await FileUtils.appDocDir;
      final pdfPath =
          '${appDoc.path}/${widget.scan.scanPath}/pdf/${widget.scan.pdfFilename}';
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

  Future<void> _saveToGallery() async {
    HapticFeedback.lightImpact();
    final hasPermission = await PermissionUtils.requestPhotos(context);
    if (!hasPermission || !mounted) return;

    try {
      final appDoc = await FileUtils.appDocDir;
      final scanDir = '${appDoc.path}/${widget.scan.scanPath}';

      for (final pageName in widget.scan.pageNamesInOrder) {
        final imagePath = '$scanDir/$pageName';
        await Gal.putImage(imagePath);
      }

      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          '${widget.scan.noOfPages} image(s) saved to gallery.',
        );
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? AppColors.darkBackground : AppColors.background;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final pageCount = widget.scan.pageNamesInOrder.length;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: BouncyTap(
          onTap: () => Navigator.of(context).pop(),
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.arrow_back_ios_new_rounded),
          ),
        ),
        title: Text(
          widget.scan.scanName,
          style: context.textTheme.titleMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          BouncyTap(
            onTap: _sharePdf,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Icon(Icons.share_outlined),
            ),
          ),
        ],
      ),

      body: _scanDirPath == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // ── Page viewer ──
                Expanded(
                  child: Hero(
                    tag: 'scan-card-${widget.scan.id}',
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: pageCount,
                      onPageChanged: (i) => setState(() => _currentPage = i),
                      itemBuilder: (_, i) {
                        final imagePath =
                            '$_scanDirPath/${widget.scan.pageNamesInOrder[i]}';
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
                                      Icons.broken_image_outlined,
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

                // ── Page indicator ──
                if (pageCount > 1) ...[
                  const SizedBox(height: 8),
                  OnboardingIndicator(
                    count: pageCount,
                    currentIndex: _currentPage,
                  ),
                ],

                // ── Action bar ──
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    16,
                    16,
                    MediaQuery.of(context).padding.bottom + 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: BouncyTap(
                          onTap: _sharePdf,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              border: Border.all(color: accentColor),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.share_outlined,
                                    size: 18, color: accentColor),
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
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: BouncyTap(
                          onTap: _saveToGallery,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: accentColor,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.save_alt_outlined,
                                    size: 18, color: Colors.white),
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
    );
  }
}
