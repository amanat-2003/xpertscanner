import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'package:provider/provider.dart';
import '../../features/library/models/scan_model.dart';
import '../../features/library/providers/ocr_provider.dart';
import '../../features/onboarding/providers/tutorial_provider.dart';
import '../../features/onboarding/views/widgets/tutorial_highlight.dart';
import 'bouncy_tap.dart';
import 'drag_handle.dart';
import 'glass_container.dart';

/// Bottom sheet with all available actions for a scan. Shared by Library
/// cards, Finder long-press, and the scan-detail page More menu.
class ScanMoreBottomSheet extends StatelessWidget {
  final VoidCallback onSharePdf;
  final VoidCallback onExportDocument;
  final VoidCallback onSavePdfToDevice;
  final VoidCallback onSaveToGallery;
  final VoidCallback onEditScan;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback onSetPassword;
  final VoidCallback onSignPdf;
  final VoidCallback onPrintPdf;
  final VoidCallback onCombineScans;
  final bool hasPassword;
  final ScanModel scan;
  final VoidCallback onOcr;
  final VoidCallback onAskAi;
  final ScrollController? scrollController;

  const ScanMoreBottomSheet({
    super.key,
    required this.onSharePdf,
    required this.onExportDocument,
    required this.onSavePdfToDevice,
    required this.onSaveToGallery,
    required this.onEditScan,
    required this.onRename,
    required this.onMove,
    required this.onDelete,
    required this.onSetPassword,
    required this.onSignPdf,
    required this.onPrintPdf,
    required this.onCombineScans,
    required this.hasPassword,
    required this.scan,
    required this.onOcr,
    required this.onAskAi,
    this.scrollController,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onSharePdf,
    required VoidCallback onExportDocument,
    required VoidCallback onSavePdfToDevice,
    required VoidCallback onSaveToGallery,
    required VoidCallback onEditScan,
    required VoidCallback onRename,
    required VoidCallback onMove,
    required VoidCallback onDelete,
    required VoidCallback onSetPassword,
    required VoidCallback onSignPdf,
    required VoidCallback onPrintPdf,
    required VoidCallback onCombineScans,
    required bool hasPassword,
    required ScanModel scan,
    required VoidCallback onOcr,
    required VoidCallback onAskAi,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.25,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, controller) => GlassContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: ScanMoreBottomSheet(
            onSharePdf: onSharePdf,
            onExportDocument: onExportDocument,
            onSavePdfToDevice: onSavePdfToDevice,
            onSaveToGallery: onSaveToGallery,
            onEditScan: onEditScan,
            onRename: onRename,
            onMove: onMove,
            onDelete: onDelete,
            onSetPassword: onSetPassword,
            onSignPdf: onSignPdf,
            onPrintPdf: onPrintPdf,
            onCombineScans: onCombineScans,
            hasPassword: hasPassword,
            scan: scan,
            onOcr: onOcr,
            onAskAi: onAskAi,
            scrollController: controller,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Auto-scroll to the bottom if the user is looking for the password task
    final tutorial = context.read<TutorialProvider>();
    if (tutorial.activeTask == TutorialTask.setPassword && scrollController != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scrollController!.hasClients) {
          scrollController!.animateTo(
            scrollController!.position.maxScrollExtent,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOut,
          );
        }
      });
    }

    return SafeArea(
      child: ListView(
        controller: scrollController,
        shrinkWrap: true,
        children: [
          const DragHandle(),
          
          Consumer<OcrProvider>(
            builder: (context, ocr, _) {
              final isProcessingThis = ocr.processingScanId == scan.id;
              final effectiveLastOcrAt = ocr.getEffectiveLastOcrAt(scan);

              String buttonText;
              if (isProcessingThis) {
                buttonText = 'Extracting... ${ocr.currentProgress}/${ocr.totalPages}';
              } else if (effectiveLastOcrAt == null) {
                buttonText = 'Waiting in queue...';
              } else {
                buttonText = 'OCR Again';
              }
              
              return TutorialHighlight(
                targetTask: TutorialTask.ocr,
                tooltipMessage: 'Tap here to extract text!',
                child: _tile(
                  LucideIcons.fileText, 
                  buttonText, 
                  (isProcessingThis || effectiveLastOcrAt == null) ? null : () {
                    context.read<TutorialProvider>().markTaskCompleted(TutorialTask.ocr);
                    onOcr();
                  }, 
                  context,
                  color: (isProcessingThis || effectiveLastOcrAt == null) ? AppColors.textHint : AppColors.primary,
                ),
              );
            },
          ),
          
          TutorialHighlight(
            targetTask: TutorialTask.askAi,
            tooltipMessage: 'Tap here to chat with the AI!',
            child: _tile(
              LucideIcons.sparkles,
              'Ask AI / Summary',
              () {
                context.read<TutorialProvider>().markTaskCompleted(TutorialTask.askAi);
                onAskAi();
              },
              context,
            ),
          ),
          const Divider(),
          
          _tile(LucideIcons.share2, 'Share PDF', onSharePdf, context),
          _tile(LucideIcons.fileArchive, 'Compress PDF', onSharePdf, context),
          _tile(LucideIcons.fileOutput, 'Export Document...', onExportDocument, context),
          _tile(
            LucideIcons.fileDown,
            'Save PDF to device',
            onSavePdfToDevice,
            context,
          ),
          _tile(
            LucideIcons.download,
            'Save Images to Gallery',
            onSaveToGallery,
            context,
          ),
          _tile(LucideIcons.pencil, 'Edit Scan', onEditScan, context),
          _tile(LucideIcons.layers, 'Combine Scans', onCombineScans, context),
          _tile(LucideIcons.fileEdit, 'Rename', onRename, context),
          _tile(LucideIcons.folderInput, 'Move', onMove, context),
          const Divider(),
          TutorialHighlight(
            targetTask: TutorialTask.setPassword,
            tooltipMessage: 'Tap here to lock your document!',
            child: _tile(
              hasPassword ? LucideIcons.unlock : LucideIcons.lock,
              hasPassword ? 'Remove/Update Password' : 'Set Password',
              () {
                context.read<TutorialProvider>().markTaskCompleted(TutorialTask.setPassword);
                onSetPassword();
              },
              context,
            ),
          ),
          _tile(
            LucideIcons.penTool,
            'Sign This Doc',
            onSignPdf,
            context,
            isDisabled: true,
          ),
          _tile(LucideIcons.printer, 'Print', onPrintPdf, context),
          const Divider(),
          _tile(
            LucideIcons.trash2,
            'Delete',
            onDelete,
            context,
            color: AppColors.error,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _tile(
    IconData icon,
    String label,
    VoidCallback? onTap,
    BuildContext context, {
    Color? color,
    bool isDisabled = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDisabled
        ? (isDark ? AppColors.darkTextHint : AppColors.textHint)
        : (color ??
              (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary));

    return BouncyTap(
      onTap: isDisabled || onTap == null
          ? null
          : () {
              Navigator.pop(context);
              onTap.call();
            },
      child: ListTile(
        leading: Icon(icon, color: labelColor),
        title: Row(
          children: [
            Text(label, style: TextStyle(color: labelColor)),
            if (isDisabled) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.darkTextHint : AppColors.textHint)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'COMING SOON',
                  style: TextStyle(
                    fontSize: 9,
                    color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                  ),
                ),
              ),
            ],
          ],
        ),
        onTap: null,
      ),
    );
  }
}
