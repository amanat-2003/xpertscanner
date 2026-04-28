import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/services/gallery_service.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/services/share_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../data/scan_model.dart';
import '../data/scan_repository.dart';
import '../providers/library_provider.dart';
import 'widgets/featured_scan_card.dart';
import 'widgets/rename_scan_dialog.dart';
import 'widgets/save_to_gallery_dialog.dart';
import 'widgets/scan_list_tile.dart';
import 'widgets/scan_more_bottom_sheet.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<LibraryProvider>();
      if (!p.initialised) p.refresh();
    });
  }

  Future<void> _sharePdf(Scan scan) async {
    final repo = context.read<ScanRepository>();
    final pdf = await repo.findLatestPdf(scan);
    if (pdf == null) {
      AppSnackbar.showError('No PDF found for this scan.');
      return;
    }
    await ShareService.instance.sharePdf(pdf, subject: scan.scanName);
  }

  Future<void> _saveToGallery(Scan scan) async {
    final indices = await SaveToGalleryDialog.show(context, scan.noOfPages);
    if (indices == null || !mounted) return;
    final perm = await PermissionService.instance.ensurePhotosAddOnly();
    if (perm != PermissionResult.granted) {
      AppSnackbar.showError(AppStrings.photosPermissionDenied);
      return;
    }
    final repo = context.read<ScanRepository>();
    final files = await repo.resolvePageFiles(scan);
    final selected = [for (final i in indices) if (i < files.length) files[i]];
    final ok = await GalleryService.instance.saveAll(selected);
    AppSnackbar.showInfo('Saved $ok image(s) to your Photos.');
  }

  Future<void> _delete(Scan scan) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete scan?',
      message: 'This permanently deletes "${scan.scanName}" and its files.',
      confirmLabel: AppStrings.delete,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.read<ScanRepository>().delete(scan);
    if (!mounted) return;
    context.read<LibraryProvider>().removeScan(scan.scanId);
    AppSnackbar.showInfo('Deleted.');
  }

  Future<void> _rename(Scan scan) async {
    final newName = await RenameScanDialog.show(context, scan.scanName);
    if (newName == null || newName.isEmpty || !mounted) return;
    final updated =
        await context.read<ScanRepository>().rename(scan.scanId, newName);
    if (!mounted) return;
    context.read<LibraryProvider>().replaceScan(updated);
  }

  Future<void> _move(Scan scan) async {
    context.push(RoutePaths.moveScanFor(scan.scanId), extra: scan);
  }

  Future<void> _onMore(Scan scan) async {
    final action = await ScanMoreBottomSheet.show(context);
    if (action == null || !mounted) return;
    switch (action) {
      case ScanMoreAction.sharePdf:
        await _sharePdf(scan);
      case ScanMoreAction.saveToGallery:
        await _saveToGallery(scan);
      case ScanMoreAction.delete:
        await _delete(scan);
      case ScanMoreAction.rename:
        await _rename(scan);
      case ScanMoreAction.move:
        await _move(scan);
      case ScanMoreAction.edit:
        AppSnackbar.showInfo('Edit existing scan: ${AppStrings.comingSoon}');
      case ScanMoreAction.setPassword:
      case ScanMoreAction.signDoc:
      case ScanMoreAction.print:
        AppSnackbar.showInfo(AppStrings.comingSoon);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.library),
      ),
      body: RefreshIndicator(
        onRefresh: library.refresh,
        child: _Body(
          library: library,
          onSharePdf: _sharePdf,
          onSaveToGallery: _saveToGallery,
          onDelete: _delete,
          onMore: _onMore,
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.library,
    required this.onSharePdf,
    required this.onSaveToGallery,
    required this.onDelete,
    required this.onMore,
  });

  final LibraryProvider library;
  final void Function(Scan scan) onSharePdf;
  final void Function(Scan scan) onSaveToGallery;
  final void Function(Scan scan) onDelete;
  final void Function(Scan scan) onMore;

  @override
  Widget build(BuildContext context) {
    if (library.loading && !library.initialised) {
      return const Center(child: CircularProgressIndicator());
    }
    if (library.scans.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 96),
          EmptyState(
            icon: Icons.inbox_outlined,
            title: AppStrings.noScansYet,
            message: AppStrings.noScansHint,
          ),
        ],
      );
    }
    final featured = library.featured!;
    final rest = library.scans.skip(1).toList();
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.featuredScan,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              FeaturedScanCard(
                scan: featured,
                onSharePdf: () => onSharePdf(featured),
                onSaveToGallery: () => onSaveToGallery(featured),
                onDelete: () => onDelete(featured),
                onMore: () => onMore(featured),
                onTap: () =>
                    context.push(RoutePaths.scanViewerFor(featured.scanId)),
              ),
            ],
          ),
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text('All scans',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final s in rest)
            ScanListTile(
              scan: s,
              onTap: () => context.push(RoutePaths.scanViewerFor(s.scanId)),
              onMore: () => onMore(s),
            ),
        ],
      ],
    );
  }
}
