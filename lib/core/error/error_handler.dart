import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import 'app_exception.dart';
import '../logger/app_logger.dart';
import '../utils/snackbar_utils.dart';

/// Global error handler — converts raw exceptions into user-friendly messages
/// and shows a Snackbar.
class ErrorHandler {
  ErrorHandler._();

  /// Handle an error: log it, map to a user message, and show a snackbar.
  static void handle(BuildContext context, Object error) {
    final message = _userMessage(error);
    logger.logRed('ErrorHandler: $error');
    SnackbarUtils.showError(context, message);
  }

  /// Map common exceptions to human-readable strings.
  static String _userMessage(Object error) {
    if (error is AppException) return error.message;

    if (error is supa.AuthException) {
      return error.message;
    }

    if (error is supa.PostgrestException) {
      return 'Database error: ${error.message}';
    }

    if (error is SocketException) {
      return 'No internet connection. Please try again.';
    }

    if (error is HttpException) {
      return 'Server error. Please try again later.';
    }

    if (error is Exception) {
      return error.toString().replaceAll('Exception: ', '');
    }

    return error is String ? error : 'Something went wrong. Please try again.';
  }
}
