import 'package:retry/retry.dart';
import '../logger/app_logger.dart';

class RetryUtils {
  RetryUtils._();

  /// Wraps an asynchronous function with a standard retry mechanism.
  /// Default: 3 attempts with an exponential backoff maxing out at 3 seconds per delay.
  static Future<T> withRetry<T>(
    Future<T> Function() fn, {
    int maxAttempts = 3,
    Duration maxDelay = const Duration(seconds: 3),
    bool Function(Exception)? retryIf,
  }) {
    return retry(
      fn,
      maxAttempts: maxAttempts,
      maxDelay: maxDelay,
      retryIf: retryIf ?? (e) => true,
      onRetry: (e) {
        logger.logYellow('RetryUtils: Retrying operation due to -> $e');
      },
    );
  }
}
