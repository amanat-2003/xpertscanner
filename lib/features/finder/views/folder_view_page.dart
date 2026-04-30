import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/models/scan_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../library/providers/library_provider.dart';
import '../providers/finder_provider.dart';
import 'widgets/scan_tile.dart';

const _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  childAspectRatio: 0.85,
);

/// Shows every scan inside a custom folder.
///
/// Reached via tap on a folder tile in the Finder. Mirrors the Finder
/// root's grid/list toggle but does NOT enable drag-drop (per spec —
/// move is available through long-press → "Move").
class FolderViewPage extends StatefulWidget {
  final String folderName;

  const FolderViewPage({super.key, required this.folderName});

  @override
  State<FolderViewPage> createState() => _FolderViewPageState();
}

class _FolderViewPageState extends State<FolderViewPage> {
  List<Directory> _scanDirs = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final dirs = await context.read<FinderProvider>().listScansInFolder(
        widget.folderName,
      );
      if (!mounted) return;
      setState(() {
        _scanDirs = dirs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  ScanModel? _resolveScan(String uuid, LibraryProvider library) {
    for (final s in library.scans) {
      if (s.id == uuid) return s;
    }
    return null;
  }

  void _openScan(ScanModel scan) {
    HapticFeedback.lightImpact();
    context.push(RoutePaths.scanDetail, extra: scan);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<FinderProvider, LibraryProvider>(
      builder: (context, finder, library, _) {
        final isList = finder.viewMode == FinderViewMode.list;
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.folderName),
            actions: [
              IconButton(
                tooltip: isList ? 'Grid view' : 'List view',
                icon: Icon(
                  isList ? Icons.grid_view_rounded : Icons.view_list_rounded,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  finder.toggleViewMode();
                },
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: _buildBody(library, isList: isList),
          ),
        );
      },
    );
  }

  Widget _buildBody(LibraryProvider library, {required bool isList}) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            style: context.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_scanDirs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.folder_open_outlined,
              size: 64,
              color: AppColors.textHint,
            ),
            const SizedBox(height: 12),
            Text(
              'This folder is empty',
              style: context.textTheme.titleMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final children = List.generate(_scanDirs.length, (i) {
      final dir = _scanDirs[i];
      final uuid = dir.path.split(Platform.pathSeparator).last.split('/').last;
      final scan = _resolveScan(uuid, library);
      return ScanTile(
        scan: scan,
        fallbackLabel: uuid,
        onTap: scan != null ? () => _openScan(scan) : () {},
        isGrid: !isList,
      );
    });

    if (isList) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: children.length,
        itemBuilder: (_, i) => children[i],
        separatorBuilder: (_, __) => const SizedBox(height: 8),
      );
    }

    return GridView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      gridDelegate: _kGridDelegate,
      children: children,
    );
  }
}
