import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Global snackbar helpers — call from anywhere with a BuildContext or via the global key.
class SnackbarUtils {
  SnackbarUtils._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static void showError(BuildContext? context, String message) {
    _show(
      context,
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: AppColors.error,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  static void showSuccess(BuildContext? context, String message) {
    _show(
      context,
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static void showInfo(BuildContext? context, String message) {
    _show(
      context,
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  static void _show(BuildContext? context, SnackBar snackBar) {
    final messenger = messengerKey.currentState ??
        (context != null && context.mounted ? ScaffoldMessenger.maybeOf(context) : null);
    
    if (messenger != null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(snackBar);
    }
  }
}
