import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../providers/finder_provider.dart';
import 'widgets/create_folder_dialog.dart';

/// Page to move a scan to a different folder.
/// Receives the [ScanModel] to move via GoRouter extra.
class MoveScanPage extends StatefulWidget {
  final ScanModel scan;

  const MoveScanPage({super.key, required this.scan});

  @override
  State<MoveScanPage> createState() => _MoveScanPageState();
}

class _MoveScanPageState extends State<MoveScanPage> {
  String? _selectedFolderId;

  @override
  void initState() {
    super.initState();
    _selectedFolderId = widget.scan.folderId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FinderProvider>().loadFolders();
    });
  }

  Future<void> _createFolder() async {
    final name = await CreateFolderDialog.show(context);
    if (name == null || !mounted) return;
    try {
      await context.read<FinderProvider>().createFolder(name);
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _move() async {
    if (_selectedFolderId == widget.scan.folderId) {
      Navigator.pop(context);
      return;
    }

    try {
      await context.read<LibraryProvider>().moveScan(
        widget.scan,
        _selectedFolderId,
      );
      if (mounted) {
        SnackbarUtils.showSuccess(context, 'Scan moved.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Move Scan'),
        actions: [TextButton(onPressed: _move, child: const Text('Done'))],
      ),
      body: SafeArea(
        top: false,
        child: Consumer<FinderProvider>(
          builder: (_, finder, _) {
            return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Choose destination',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              RadioGroup<String?>(
                groupValue: _selectedFolderId,
                onChanged: (v) => setState(() => _selectedFolderId = v),
                child: Column(
                  children: [
                    // ── Root option ──
                    const RadioListTile<String?>(
                      title: Text('Root (No folder)'),
                      secondary: Icon(LucideIcons.home),
                      value: null,
                    ),

                    // ── Existing folders ──
                    ...finder.folders.map(
                      (folder) => RadioListTile<String?>(
                        title: Text(folder.folderName),
                        secondary: const Icon(LucideIcons.folder),
                        value: folder.id,
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 32),

              // ── Create new folder ──
              OutlinedButton.icon(
                onPressed: _createFolder,
                icon: const Icon(LucideIcons.folderPlus),
                label: const Text('Create New Folder'),
              ),
            ],
          );
        },
        ),
      ),
    );
  }
}
