import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config/app_keys.dart';
import '../utils/logger.dart';
import 'app_exception.dart';
import 'failure_mapper.dart';

/// Hooks Flutter + platform error streams and surfaces user-facing snackbars
/// using the root ScaffoldMessenger key. Call [install] once at startup.
class GlobalErrorHandler {
  GlobalErrorHandler._();

  static void install() {
    FlutterError.onError = (details) {
      AppLogger.e('FlutterError', details.exception, details.stack);
      _showSnack(FailureMapper.map(details.exception, details.stack).message);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      AppLogger.e('PlatformDispatcher', error, stack);
      _showSnack(FailureMapper.map(error, stack).message);
      return true; // mark handled
    };
  }

  /// Imperative entry point for repositories / providers that catch and want
  /// to surface a message without a BuildContext.
  static void report(Object error, [StackTrace? stack]) {
    AppLogger.e('Reported', error, stack);
    final mapped =
        error is AppException ? error : FailureMapper.map(error, stack);
    _showSnack(mapped.message);
  }

  static void _showSnack(String message) {
    final messenger = AppKeys.scaffoldMessenger.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }
}
