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
  String? _selectedFolder;

  @override
  void initState() {
    super.initState();
    _selectedFolder = widget.scan.folderName;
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
    // No change needed.
    if (_selectedFolder == widget.scan.folderName) {
      Navigator.pop(context);
      return;
    }

    try {
      await context.read<LibraryProvider>().moveScan(
        widget.scan,
        _selectedFolder,
      );
      if (mounted) {
        // Refresh finder UI so it reflects the new location immediately.
        context.read<FinderProvider>().loadFileSystem();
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
          builder: (_, finder, __) {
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

              // ── Root option ──
              RadioListTile<String?>(
                title: const Text('Root (No folder)'),
                secondary: const Icon(LucideIcons.home),
                value: null,
                groupValue: _selectedFolder,
                onChanged: (v) => setState(() => _selectedFolder = v),
              ),

              // ── Existing folders ──
              ...finder.folderNames.map(
                (name) => RadioListTile<String?>(
                  title: Text(name),
                  secondary: const Icon(LucideIcons.folder),
                  value: name,
                  groupValue: _selectedFolder,
                  onChanged: (v) => setState(() => _selectedFolder = v),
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
