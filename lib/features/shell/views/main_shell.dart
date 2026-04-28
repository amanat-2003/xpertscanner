import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/utils/permission_utils.dart';
import '../../finder/views/finder_tab.dart';
import '../../library/views/library_tab.dart';
import '../../scanner/providers/scanner_provider.dart';
import '../providers/navigation_provider.dart';

/// Main app shell — BottomNavigationBar (Library | Finder) with
/// a central FAB that triggers the document scanner.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _tabs = [LibraryTab(), FinderTab()];

  Future<void> _onScanPressed(BuildContext context) async {
    // Request camera permission.
    final granted = await PermissionUtils.requestCamera(context);
    if (!granted) return;

    if (!context.mounted) return;

    try {
      final scanner = context.read<ScannerProvider>();
      await scanner.startScan();

      if (!context.mounted) return;

      // If scanner returned images, navigate to edit page.
      if (scanner.imagePaths.isNotEmpty) {
        context.push(RoutePaths.editScan);
      }
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NavigationProvider>(
      builder: (_, nav, __) {
        return Scaffold(
          appBar: AppBar(
            title: Text(
              nav.currentIndex == 0 ? 'Library' : 'My Files',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: IndexedStack(index: nav.currentIndex, children: _tabs),

          // ── Bottom Nav ──
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: nav.currentIndex,
            onTap: nav.setIndex,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.library_books_outlined),
                activeIcon: Icon(Icons.library_books),
                label: 'Library',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.folder_outlined),
                activeIcon: Icon(Icons.folder),
                label: 'Finder',
              ),
            ],
          ),

          // ── Central scan FAB ──
          floatingActionButton: FloatingActionButton(
            onPressed: () => _onScanPressed(context),
            child: const Icon(Icons.document_scanner_rounded, size: 28),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
        );
      },
    );
  }
}
