import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class _AppLogger {
  const _AppLogger();

  static const String _reset = '\x1B[0m';
  static const String _red = '\x1B[31m';
  static const String _green = '\x1B[32m';
  static const String _yellow = '\x1B[33m';
  static const String _blue = '\x1B[34m';
  static const String _orange =
      '\x1B[38;5;208m'; // 256-color literal for orange

  void _logClean(String color, String message) {
    if (kDebugMode) {
      developer.log('$color$message$_reset', name: '');
    }
  }

  void logRed(String message) => _logClean(_red, message);
  void logGreen(String message) => _logClean(_green, message);
  void logYellow(String message) => _logClean(_yellow, message);
  void logBlue(String message) => _logClean(_blue, message);
  void logOrange(String message) => _logClean(_orange, message);
}

/// Global logger instance
const logger = _AppLogger();
