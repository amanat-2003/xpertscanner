import 'package:flutter/material.dart';

import '../config/app_keys.dart';

/// Imperative snackbar API that works without a BuildContext (uses the root
/// ScaffoldMessenger key). Prefer this over directly calling
/// `ScaffoldMessenger.of(context)` when emitting from providers/services.
class AppSnackbar {
  AppSnackbar._();

  static void showInfo(String message) =>
      _show(message, isError: false);

  static void showError(String message) =>
      _show(message, isError: true);

  static void _show(String message, {required bool isError}) {
    final messenger = AppKeys.scaffoldMessenger.currentState;
    if (messenger == null) return;

    final theme = AppKeys.scaffoldMessenger.currentContext != null
        ? Theme.of(AppKeys.scaffoldMessenger.currentContext!)
        : null;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError && theme != null
              ? theme.colorScheme.error
              : null,
        ),
      );
  }
}
