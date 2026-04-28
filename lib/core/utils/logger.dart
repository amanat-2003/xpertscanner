import 'package:logger/logger.dart' as pkg;

/// App-wide logger. Wrap once so swapping the implementation later is local.
class AppLogger {
  AppLogger._();
  static final pkg.Logger _log = pkg.Logger(
    printer: pkg.PrettyPrinter(methodCount: 0, colors: true, printEmojis: false),
  );

  static void d(Object msg) => _log.d(msg);
  static void i(Object msg) => _log.i(msg);
  static void w(Object msg, [Object? error, StackTrace? st]) =>
      _log.w(msg, error: error, stackTrace: st);
  static void e(Object msg, [Object? error, StackTrace? st]) =>
      _log.e(msg, error: error, stackTrace: st);
}
