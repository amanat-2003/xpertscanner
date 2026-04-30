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

    final scanner = context.read<ScannerProvider>();
    try {
      await scanner.startScan();

      if (!context.mounted) {
        scanner.clearLaunchingFlag();
        return;
      }

      if (scanner.imagePaths.isNotEmpty) {
        // Push BEFORE clearing the launching flag so the overlay is
        // never absent while the new route is in-flight — prevents the
        // brief MainShell flash users were seeing.
        await context.push(RoutePaths.editScan);
      }
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    } finally {
      scanner.clearLaunchingFlag();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NavigationProvider>(
      builder: (_, nav, _) {
        return Stack(
          children: [
            Scaffold(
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
                  child:
                      FloatingActionButton(
                        onPressed: () => _onScanPressed(context),
                        child: const Icon(
                          Icons.document_scanner_rounded,
                          size: 28,
                        ),
                      ).animate().scale(
                        begin: const Offset(0, 0),
                        duration: 400.ms,
                        curve: Curves.elasticOut,
                      ),
                ),
              ),
              floatingActionButtonLocation:
                  FloatingActionButtonLocation.centerDocked,
            ),

            // ── Scanner-launch overlay ──
            // Covers the shell from the moment the FAB is tapped until the
            // Edit Scan route is on screen (or the launch fails). Without
            // this, the user briefly sees the empty MainShell between the
            // platform scanner closing and the next route being pushed.
            Selector<ScannerProvider, bool>(
              selector: (_, s) => s.isLaunchingScanner,
              builder: (_, isLaunching, __) {
                if (!isLaunching) return const SizedBox.shrink();
                return const _ScannerLaunchOverlay();
              },
            ),
          ],
        );
      },
    );
  }
}

/// Full-screen blocking loader shown during the brief window between the
/// FAB tap and the Edit Scan page being pushed.
class _ScannerLaunchOverlay extends StatelessWidget {
  const _ScannerLaunchOverlay();

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: Container(
        color: Colors.black.withValues(alpha: 0.55),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: 18),
            Text(
              'Preparing your scan…',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
