import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/utils/permission_utils.dart';
import '../../finder/views/finder_tab.dart';
import '../../library/views/library_tab.dart';
import '../../scanner/providers/scanner_provider.dart';
import '../providers/navigation_provider.dart';
import 'widgets/glassmorphic_bottom_nav.dart';

/// Main app shell — glassmorphic bottom nav + animated contextual FAB.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _tabs = [LibraryTab(), FinderTab()];

  Future<void> _onScanPressed(BuildContext context) async {
    HapticFeedback.mediumImpact();

    final granted = await PermissionUtils.requestCamera(context);
    if (!granted) return;

    if (!context.mounted) return;

    try {
      final scanner = context.read<ScannerProvider>();
      await scanner.startScan();

      if (!context.mounted) return;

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
      builder: (_, nav, _) {
        return Scaffold(
          extendBody: true,
          extendBodyBehindAppBar: true,
          body: IndexedStack(index: nav.currentIndex, children: _tabs),

          // ── Glassmorphic bottom nav ──
          bottomNavigationBar: GlassmorphicBottomNav(
            currentIndex: nav.currentIndex,
            onTap: nav.setIndex,
          ),

          // ── Contextual scan FAB (hides on scroll-down) ──
          floatingActionButton: AnimatedSlide(
            offset: nav.fabVisible ? Offset.zero : const Offset(0, 2),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: AnimatedOpacity(
              opacity: nav.fabVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: FloatingActionButton(
                onPressed: () => _onScanPressed(context),
                child: const Icon(Icons.document_scanner_rounded, size: 28),
              )
                  .animate()
                  .scale(
                    begin: const Offset(0, 0),
                    duration: 400.ms,
                    curve: Curves.elasticOut,
                  ),
            ),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
        );
      },
    );
  }
}
