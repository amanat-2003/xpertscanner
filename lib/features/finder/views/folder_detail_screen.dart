import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../library/data/scan_model.dart';
import '../providers/finder_provider.dart';
import 'widgets/scan_grid_tile.dart';

class FolderDetailScreen extends StatefulWidget {
  const FolderDetailScreen({super.key, required this.folderId});
  final String folderId;

  @override
  State<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends State<FolderDetailScreen> {
  late Future<List<Scan>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<FinderProvider>().fetchScansInFolder(widget.folderId);
  }

  Future<void> _refresh() async {
    setState(() {
      _future =
          context.read<FinderProvider>().fetchScansInFolder(widget.folderId);
    });
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final folder = context.watch<FinderProvider>().folderById(widget.folderId);
    return Scaffold(
      appBar: AppBar(title: Text(folder?.displayName ?? 'Folder')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Scan>>(
          future: _future,
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final scans = snap.data ?? const [];
            if (scans.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 96),
                  EmptyState(
                    icon: Icons.description_outlined,
                    title: 'No scans here yet',
                  ),
                ],
              );
            }
            return GridView.builder(
              padding: const EdgeInsets.all(AppSpacing.lg),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 0.78,
              ),
              itemCount: scans.length,
              itemBuilder: (_, i) => ScanGridTile(
                scan: scans[i],
                onTap: () =>
                    context.push(RoutePaths.scanViewerFor(scans[i].scanId)),
              ),
            );
          },
        ),
      ),
    );
  }
}
