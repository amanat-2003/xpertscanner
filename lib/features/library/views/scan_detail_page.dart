import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/models/scan_model.dart';
import '../../../core/services/scan_actions_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/page_indicator.dart';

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

  void _sharePdf() => ScanActionsService.share(context, widget.scan);
  void _saveToGallery() =>
      ScanActionsService.saveToGallery(context, widget.scan);

  void _openMore() => ScanActionsService.openMoreSheet(context, widget.scan);
  void _renameScan() => ScanActionsService.rename(context, widget.scan);
  void _editScan() => ScanActionsService.editScan(context, widget.scan);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : AppColors.background;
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
            onTap: _renameScan,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Icon(Icons.drive_file_rename_outline),
            ),
          ),
          BouncyTap(
            onTap: _editScan,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Icon(Icons.edit_outlined),
            ),
          ),
          BouncyTap(
            onTap: _openMore,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Icon(Icons.more_vert_rounded),
            ),
          ),
        ],
      ),

      body: SafeArea(
        top: false, // appBar handles top inset.
        child: _scanDirPath == null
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
                    PageIndicator(count: pageCount, currentIndex: _currentPage),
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
                                  Icon(
                                    Icons.share_outlined,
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
                                  Icon(
                                    Icons.save_alt_outlined,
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
