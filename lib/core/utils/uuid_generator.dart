import 'package:uuid/uuid.dart';

/// Single source of UUIDs so we can swap algorithms (v4/v7) in one place.
class UuidGenerator {
  UuidGenerator._();
  static const _uuid = Uuid();
  static String v4() => _uuid.v4();
}
