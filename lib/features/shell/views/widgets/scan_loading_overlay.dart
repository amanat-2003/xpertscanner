import 'package:lucide_icons/lucide_icons.dart';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/route_paths.dart';
import '../../../../core/error/error_handler.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../new_or_edit_scan/providers/scanner_provider.dart';

/// Shared Hero tag used to morph the FAB into the loader and on into the
/// EditScanPage app-bar icon.
const String kScanFlowHeroTag = 'scan-flow';

/// Full-screen, glassmorphic loading screen that hosts the scanner flow.
/// Pushed by [MainShell._onScanPressed] BEFORE invoking the native scanner —
/// keeps a loading visual on screen the entire time the dialog is open + a
/// brief "Preparing your scan…" frame after the user taps Next, eliminating
/// the flash of bare MainShell that used to happen.
class ScanLoadingOverlay extends StatefulWidget {
  const ScanLoadingOverlay({super.key});

  @override
  State<ScanLoadingOverlay> createState() => _ScanLoadingOverlayState();
}

class _ScanLoadingOverlayState extends State<ScanLoadingOverlay> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runScanner());
  }

  Future<void> _runScanner() async {
    // Wait for the Hero opening transition (250ms) to complete before launching the native scanner intent.
    // Launching a new Activity while Flutter is actively animating a route can cause state or surface
    // issues, leading to ML Kit's GmsDocumentScanningDelegateActivity crashing on return.
    await Future.delayed(const Duration(milliseconds: 500));

    // Wait until widget is fully mounted after delay
    if (!mounted) return;

    final scanner = context.read<ScannerProvider>();

    try {
      await scanner.startScan();

      if (!mounted) return;

      if (scanner.imagePaths.isNotEmpty) {
        // Push new-scan on top and await its result. true = saved, null/false
        // = discarded. Either way, pop this overlay so the Hero animates back
        // to the FAB.
        await context.push(
          RoutePaths.newScan,
          extra: (
            imagePaths: scanner.imagePaths.toList(),
            scanName: scanner.scanName,
          ),
        );
        if (mounted) context.pop();
      } else {
        // User cancelled the scanner.
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ErrorHandler.handle(context, e);
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.4),
      body: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Hero(
                  tag: kScanFlowHeroTag,
                  child: Material(
                    color: accent,
                    shape: const CircleBorder(),
                    elevation: 8,
                    child: const Padding(
                      padding: EdgeInsets.all(20),
                      child: Icon(
                        LucideIcons.scanLine,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Preparing your scan…',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.95),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
