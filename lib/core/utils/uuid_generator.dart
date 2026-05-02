import 'package:uuid/uuid.dart';

/// Thin wrapper around the uuid package.
class UuidGenerator {
  UuidGenerator._();

  static const _uuid = Uuid();

  /// Generate a new UUID v4 string.
  static String generate() => _uuid.v4();
}
