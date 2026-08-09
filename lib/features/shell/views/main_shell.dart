import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/utils/permission_utils.dart';
import '../../finder/views/finder_tab.dart';
import '../../library/views/library_tab.dart';
import '../providers/navigation_provider.dart';
import '../../onboarding/providers/tutorial_provider.dart';
import '../../onboarding/views/widgets/tutorial_highlight.dart';
import 'widgets/glassmorphic_bottom_nav.dart';
import 'widgets/scan_loading_overlay.dart' show kScanFlowHeroTag;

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
    HapticFeedback.heavyImpact();

    final granted = await PermissionUtils.requestCamera(context);
    if (!granted || !context.mounted) return;

    try {
      context.push(RoutePaths.scanLoading);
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
            offset: nav.fabVisible ? Offset.zero : const Offset(0, 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: AnimatedOpacity(
              opacity: nav.fabVisible ? 1.0 : 0.6,
              duration: const Duration(milliseconds: 300),
              child:
                  TutorialHighlight(
                    targetTask: TutorialTask.scan,
                    borderRadius: BorderRadius.circular(28),
                    child: FloatingActionButton(
                      heroTag: kScanFlowHeroTag,
                      onPressed: () {
                        context.read<TutorialProvider>().markTaskCompleted(TutorialTask.scan);
                        _onScanPressed(context);
                      },
                      child: const Icon(LucideIcons.scanLine, size: 28),
                    ),
                  ).animate().scale(
                    begin: const Offset(0, 0),
                    duration: 2000.ms,
                    curve: Curves.elasticInOut,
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
