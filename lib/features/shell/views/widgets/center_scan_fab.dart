import 'package:flutter/material.dart';

/// Central FAB inside the bottom-nav notch. Pressing it kicks off the
/// scanner flow — actual logic is supplied by the parent.
class CenterScanFab extends StatelessWidget {
  const CenterScanFab({super.key, required this.onPressed, this.busy = false});

  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 64,
      height: 64,
      child: FloatingActionButton(
        onPressed: busy ? null : onPressed,
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 4,
        shape: const CircleBorder(),
        child: busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                ),
              )
            : const Icon(Icons.document_scanner, size: 30),
      ),
    );
  }
}
