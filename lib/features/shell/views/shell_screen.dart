import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_paths.dart';
import '../../scanner/providers/scanner_provider.dart';
import '../providers/shell_tab_provider.dart';
import 'widgets/bottom_nav_bar.dart';
import 'widgets/center_scan_fab.dart';

/// ShellRoute body. Holds the bottom nav + central FAB; the active tab body
/// is the [child] supplied by go_router.
class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key, required this.child});

  final Widget child;

  void _onTabSelected(BuildContext context, ShellTab tab) {
    context.read<ShellTabProvider>().setTab(tab);
    switch (tab) {
      case ShellTab.library:
        context.go(RoutePaths.library);
      case ShellTab.finder:
        context.go(RoutePaths.finder);
    }
  }

  Future<void> _onScanPressed(BuildContext context) async {
    final scanner = context.read<ScannerProvider>();
    final imagePaths = await scanner.startScan();
    if (imagePaths == null || imagePaths.isEmpty || !context.mounted) return;
    context.push(
      RoutePaths.editScan,
      extra: imagePaths,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tab = context.watch<ShellTabProvider>().tab;
    final scanner = context.watch<ScannerProvider>();
    return Scaffold(
      body: child,
      floatingActionButton: CenterScanFab(
        onPressed: () => _onScanPressed(context),
        busy: scanner.busy,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: AppBottomNavBar(
        activeTab: tab,
        onTabSelected: (t) => _onTabSelected(context, t),
      ),
    );
  }
}
