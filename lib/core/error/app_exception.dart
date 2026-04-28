/// Typed error hierarchy thrown by repositories.
///
/// Views never inspect the cause directly — they show `e.message` or pass to
/// `failure_mapper.dart`. Throwing typed errors keeps catch-blocks narrow.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause, this.stackTrace});
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType($message)';
}

class AuthException extends AppException {
  const AuthException(super.message, {super.cause, super.stackTrace});
}

class NetworkException extends AppException {
  const NetworkException(super.message, {super.cause, super.stackTrace});
}

class FileSystemException extends AppException {
  const FileSystemException(super.message, {super.cause, super.stackTrace});
}

class PdfException extends AppException {
  const PdfException(super.message, {super.cause, super.stackTrace});
}

class PermissionException extends AppException {
  const PermissionException(super.message, {super.cause, super.stackTrace});
}

class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause, super.stackTrace});
}

class CancelledException extends AppException {
  const CancelledException([super.message = 'Operation cancelled']);
}

/// Catch-all for unmapped errors. Prefer a specific subclass when possible.
class GenericException extends AppException {
  const GenericException(super.message, {super.cause, super.stackTrace});
}
