import 'dart:io' show SocketException;

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../constants/app_strings.dart';
import 'app_exception.dart';

/// Converts raw errors from various layers into a typed [AppException] with
/// a user-facing message. Repositories use this when re-throwing.
class FailureMapper {
  FailureMapper._();

  static AppException map(Object error, [StackTrace? stackTrace]) {
    if (error is AppException) return error;

    if (error is sb.AuthException) {
      return AuthException(error.message, cause: error, stackTrace: stackTrace);
    }
    if (error is sb.PostgrestException) {
      // Postgres unique-violation, RLS denial, etc. surface here.
      final msg = error.message.isNotEmpty ? error.message : AppStrings.genericError;
      return NetworkException(msg, cause: error, stackTrace: stackTrace);
    }
    if (error is SocketException) {
      return NetworkException(
        AppStrings.networkError,
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (error is FormatException) {
      return ValidationException(
        error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }
    return GenericException(
      AppStrings.genericError,
      cause: error,
      stackTrace: stackTrace,
    );
  }
}
