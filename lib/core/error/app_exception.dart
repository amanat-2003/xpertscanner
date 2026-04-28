/// Base exception for app-level errors.
class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  @override
  String toString() => 'AppException($code): $message';
}

/// Thrown on authentication failures.
class AuthException extends AppException {
  const AuthException(super.message, {super.code});
}

/// Thrown on file-system operation failures.
class FileSystemException extends AppException {
  const FileSystemException(super.message, {super.code});
}

/// Thrown on network / Supabase query failures.
class NetworkException extends AppException {
  const NetworkException(super.message, {super.code});
}
