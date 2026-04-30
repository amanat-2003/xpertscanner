import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/utils/permission_utils.dart';
import '../../finder/views/finder_tab.dart';
import '../../library/views/library_tab.dart';
import '../providers/navigation_provider.dart';
import 'widgets/glassmorphic_bottom_nav.dart';
import 'widgets/scan_loading_overlay.dart';

/// Main app shell — glassmorphic bottom nav + animated contextual FAB.
///
/// FAB tap → push the [ScanLoadingOverlay] route, which itself runs the
/// native scanner and replaces itself with /edit-scan on completion. This
/// eliminates the bare-MainShell flash that occurred when the scanner
/// returned control before the next route was pushed.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _tabs = [LibraryTab(), FinderTab()];

  Future<void> _onScanPressed(BuildContext context) async {
    HapticFeedback.mediumImpact();

    final granted = await PermissionUtils.requestCamera(context);
    if (!granted || !context.mounted) return;

    try {
      Navigator.of(context).push(
        PageRouteBuilder(
          opaque: false,
          barrierDismissible: false,
          transitionDuration: const Duration(milliseconds: 250),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (_, __, ___) => const ScanLoadingOverlay(),
        ),
      );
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

          bottomNavigationBar: GlassmorphicBottomNav(
            currentIndex: nav.currentIndex,
            onTap: nav.setIndex,
          ),

          floatingActionButton: AnimatedSlide(
            offset: nav.fabVisible ? Offset.zero : const Offset(0, 2),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: AnimatedOpacity(
              opacity: nav.fabVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: Hero(
                tag: kScanFlowHeroTag,
                child: FloatingActionButton(
                  onPressed: () => _onScanPressed(context),
                  child: const Icon(
                    Icons.document_scanner_rounded,
                    size: 28,
                  ),
                )
                    .animate()
                    .scale(
                      begin: const Offset(0, 0),
                      duration: 400.ms,
                      curve: Curves.elasticOut,
                    ),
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
