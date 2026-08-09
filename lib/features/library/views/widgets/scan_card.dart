import 'dart:async';

import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/scan_thumbnail_v2.dart';
import '../../../backup/widgets/sync_button.dart';
import '../../../backup/utils/sync_helper.dart';
import '../../../backup/providers/sync_state_provider.dart';
import '../../../finder/providers/finder_provider.dart';
import '../../models/scan_model.dart';
import '../../providers/library_provider.dart';
import '../../../../features/onboarding/providers/tutorial_provider.dart';
import '../../../../features/onboarding/views/widgets/tutorial_highlight.dart';

enum ScanCardDisplayMode { card, list, gallery }

/// Premium scan card with Hero transition, drop shadow, and bouncy micro-interactions.
/// Supports multiple display modes: card, list, gallery.
class ScanCard extends StatefulWidget {
  final ScanModel scan;
  final ScanCardDisplayMode displayMode;
  final String heroTagPrefix;
  final bool isExpanded;
  final String? matchSnippet;
  final int? matchPageNumber;
  
  // Required for card mode, optional for others (usually handled by onMore bottom sheet)
  final VoidCallback? onSharePdf;
  final VoidCallback? onSaveToGallery;
  final VoidCallback? onDelete;
  
  // Handled uniformly
  final VoidCallback? onMore;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const ScanCard({
    super.key,
    required this.scan,
    this.displayMode = ScanCardDisplayMode.card,
    this.heroTagPrefix = '',
    this.isExpanded = false,
    this.matchSnippet,
    this.matchPageNumber,
    this.onSharePdf,
    this.onSaveToGallery,
    this.onDelete,
    this.onMore,
    this.onTap,
    this.onLongPress,
  });

  @override
  State<ScanCard> createState() => _ScanCardState();
}

class _ScanCardState extends State<ScanCard> {
  // Optimistic ephemeral state to immediately show feedback on tap before the background service echoes back
  SyncState? _optimisticState;

  @override
  void didUpdateWidget(ScanCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scan.updatedAt != oldWidget.scan.updatedAt ||
        widget.scan.lastBackedUpAt != oldWidget.scan.lastBackedUpAt ||
        widget.scan.scanContentUpdatedAt != oldWidget.scan.scanContentUpdatedAt) {
      // Clear optimistic state because actual data has changed
      _optimisticState = null;
    }
  }

  Future<void> _startSync(SyncState currentEffectiveState) async {
    if (currentEffectiveState == SyncState.remote) {
      await _startDownload();
      return;
    }

    setState(() {
      _optimisticState = SyncState.uploadQueued;
    });

    try {
      await SyncHelper.startUpload(context, widget.scan);
    } catch (e) {
      if (mounted) {
        setState(() {
          _optimisticState = null;
        });
      }
    }
  }

  Future<void> _startDownload() async {
    setState(() {
      _optimisticState = SyncState.downloadQueued;
    });

    try {
      await SyncHelper.startDownload(context, widget.scan);
    } catch (e) {
      if (mounted) {
        setState(() {
          _optimisticState = null;
        });
      }
    }
  }

  void _handleAction(VoidCallback? action, SyncState currentEffectiveState) {
    if (action == null) return;
    
    if (currentEffectiveState == SyncState.calculating) {
      SnackbarUtils.showInfo(context, 'Calculating sync state, please wait.');
    } else if (currentEffectiveState == SyncState.remote) {
      _startDownload();
    } else if (currentEffectiveState == SyncState.synced ||
        currentEffectiveState == SyncState.local ||
        currentEffectiveState == SyncState.uploadQueued ||
        currentEffectiveState == SyncState.uploading) {
      action();
    } else if (currentEffectiveState == SyncState.downloadQueued) {
      SnackbarUtils.showInfo(context, 'Scan is currently queued for download.');
    } else {
      SnackbarUtils.showInfo(context, 'Download in progress, please wait.');
    }
  }

  SyncState _mapGlobalToLocal(SyncStatus status) {
    switch (status) {
      case SyncStatus.uploadQueued: return SyncState.uploadQueued;
      case SyncStatus.downloadQueued: return SyncState.downloadQueued;
      case SyncStatus.uploading: return SyncState.uploading;
      case SyncStatus.downloading: return SyncState.downloading;
    }
  }

  String get _subtitleDateString {
    final updated = (widget.scan.scanContentUpdatedAt ?? widget.scan.createdAt).toLocal();
    return DateFormat('MMM d').format(updated);
  }

  Widget _buildSnippetText(BuildContext context, String snippet, int? pageNumber) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spans = <TextSpan>[];
    int current = 0;
    
    // Add page number prefix if available
    if (pageNumber != null) {
      spans.add(TextSpan(
        text: 'Page $pageNumber: ',
        style: TextStyle(
          fontWeight: FontWeight.w700, 
          fontStyle: FontStyle.normal,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      ));
    }
    
    // Parse the <b> and </b> tags returned by ts_headline
    while (true) {
      final start = snippet.indexOf('<b>', current);
      if (start == -1) {
        spans.add(TextSpan(text: snippet.substring(current)));
        break;
      }
      spans.add(TextSpan(text: snippet.substring(current, start)));
      
      final end = snippet.indexOf('</b>', start + 3);
      if (end == -1) {
        spans.add(TextSpan(
          text: snippet.substring(start + 3), 
          style: TextStyle(fontWeight: FontWeight.w700, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
        ));
        break;
      }
      spans.add(TextSpan(
        text: snippet.substring(start + 3, end), 
        style: TextStyle(fontWeight: FontWeight.w700, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
      ));
      current = end + 4;
    }

    return RichText(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(
          fontSize: 12,
          height: 1.3,
          fontStyle: FontStyle.italic,
          color: isDark ? AppColors.darkTextHint : AppColors.textHint,
        ),
        children: spans,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final globalState = context.select<SyncStateProvider, ScanSyncState?>((p) => p.getState(widget.scan.id));
    final exists = context.select<LibraryProvider, bool>((p) => p.isScanLocal(widget.scan.id));
    
    SyncState baseSyncState;
    if (!exists) {
      baseSyncState = SyncState.remote;
    } else {
      final updated = widget.scan.scanContentUpdatedAt ?? widget.scan.updatedAt;
      final backedUp = widget.scan.lastBackedUpAt;
      
      if (backedUp == null || updated.isAfter(backedUp)) {
        baseSyncState = SyncState.local;
      } else {
        baseSyncState = SyncState.synced;
      }
    }

    SyncState? optimistic = _optimisticState;
    // Clear optimistic states when real state contradicts it
    if (exists && optimistic == SyncState.downloadQueued) {
      optimistic = null;
    }

    final effectiveSyncState = globalState != null 
        ? _mapGlobalToLocal(globalState.status) 
        : (optimistic ?? baseSyncState);
    final effectiveProgress = globalState?.progress;

    switch (widget.displayMode) {
      case ScanCardDisplayMode.card:
        return _buildCardMode(context, effectiveSyncState, effectiveProgress);
      case ScanCardDisplayMode.list:
        return _buildListMode(context, effectiveSyncState, effectiveProgress);
      case ScanCardDisplayMode.gallery:
        return _buildGalleryMode(context, effectiveSyncState, effectiveProgress);
    }
  }

  Widget _buildCardMode(BuildContext context, SyncState effectiveSyncState, double? effectiveProgress) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final folderName = context.watch<FinderProvider>().folderNameFor(widget.scan.folderId);

    return Hero(
      tag: '${widget.heroTagPrefix}scan-card-${widget.scan.id}',
      child: Material(
        type: MaterialType.transparency,
        child: BouncyTap(
          scaleFactor: 0.97,
          onTap: widget.onTap != null ? () => _handleAction(widget.onTap!, effectiveSyncState) : null,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.card,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ScanThumbnailV2(
                        scan: widget.scan,
                        width: widget.isExpanded ? 100 : 56,
                        height: widget.isExpanded ? 100 : 72,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.scan.scanName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${widget.scan.noOfPages} page${widget.scan.noOfPages == 1 ? '' : 's'}  ·  $_subtitleDateString',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SyncButton(
                        syncState: effectiveSyncState,
                        progress: effectiveProgress,
                        onTap: () => _startSync(effectiveSyncState),
                      ),
                      const SizedBox(width: 8),
                      TutorialHighlight(
                        enabled: widget.isExpanded,
                        targetTasks: const [TutorialTask.askAi, TutorialTask.ocr, TutorialTask.setPassword],
                        tooltipMessage: 'Tap here to open options',
                        borderRadius: BorderRadius.circular(8),
                        child: BouncyTap(
                          onTap: () => _handleAction(widget.onMore, effectiveSyncState),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: (isDark ? AppColors.darkSurfaceVar : AppColors.surfaceVariant).withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              LucideIcons.moreHorizontal,
                              size: 18,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (widget.isExpanded && folderName != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.folder,
                          size: 14,
                          color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          folderName,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? AppColors.darkTextHint : AppColors.textHint,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.onSharePdf != null)
                        _ActionChip(
                          icon: LucideIcons.share2,
                          label: 'Share PDF',
                          color: accentColor,
                          onTap: () => _handleAction(widget.onSharePdf, effectiveSyncState),
                        ),
                      if (widget.onSaveToGallery != null)
                        _ActionChip(
                          icon: LucideIcons.download,
                          label: 'Save Images',
                          color: accentColor,
                          onTap: () => _handleAction(widget.onSaveToGallery, effectiveSyncState),
                        ),
                      if (widget.onDelete != null)
                        _ActionChip(
                          icon: LucideIcons.trash2,
                          label: 'Delete',
                          color: AppColors.error,
                          onTap: widget.onDelete!, // Delete is allowed even if remote
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListMode(BuildContext context, SyncState effectiveSyncState, double? effectiveProgress) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Hero(
      tag: '${widget.heroTagPrefix}scan-card-${widget.scan.id}',
      child: Material(
        type: MaterialType.transparency,
        child: BouncyTap(
          onTap: widget.onTap != null ? () => _handleAction(widget.onTap!, effectiveSyncState) : null,
          child: GestureDetector(
            onLongPress: widget.onLongPress,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.darkDivider : AppColors.divider,
                ),
              ),
              child: Row(
                children: [
                  ScanThumbnailV2(scan: widget.scan, width: 48, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.scan.scanName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.scan.noOfPages} page${widget.scan.noOfPages == 1 ? '' : 's'}  ·  $_subtitleDateString',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        if (widget.matchSnippet != null) ...[
                          const SizedBox(height: 6),
                          _buildSnippetText(context, widget.matchSnippet!, widget.matchPageNumber),
                        ],
                      ],
                    ),
                  ),
                  SyncButton(
                    syncState: effectiveSyncState,
                    progress: effectiveProgress,
                    onTap: () => _startSync(effectiveSyncState),
                  ),
                  if (widget.onMore != null)
                    TutorialHighlight(
                      enabled: widget.isExpanded,
                      targetTasks: const [TutorialTask.askAi, TutorialTask.ocr, TutorialTask.setPassword],
                      tooltipMessage: 'Tap here for options',
                      borderRadius: BorderRadius.circular(8),
                      child: BouncyTap(
                        onTap: () => _handleAction(widget.onMore, effectiveSyncState),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(LucideIcons.moreVertical, size: 20),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGalleryMode(BuildContext context, SyncState effectiveSyncState, double? effectiveProgress) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Hero(
      tag: '${widget.heroTagPrefix}scan-card-${widget.scan.id}',
      child: Material(
        type: MaterialType.transparency,
        child: BouncyTap(
          onTap: widget.onTap != null ? () => _handleAction(widget.onTap!, effectiveSyncState) : null,
          child: GestureDetector(
            onLongPress: widget.onLongPress,
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.darkDivider : AppColors.divider,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ScanThumbnailV2(
                          scan: widget.scan,
                          borderRadius: BorderRadius.zero,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Text(
                          widget.scan.scanName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        shape: BoxShape.circle,
                      ),
                      child: SyncButton(
                        syncState: effectiveSyncState,
                        progress: effectiveProgress,
                        onTap: () => _startSync(effectiveSyncState),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
               label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
