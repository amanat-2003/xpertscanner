/// Helpers for filename-safe timestamps and human-readable date copy.
class TimestampUtils {
  TimestampUtils._();

  /// `20260428_153022` — sortable, FS-safe.
  static String fileSafe([DateTime? when]) {
    final dt = (when ?? DateTime.now()).toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}${two(dt.month)}${two(dt.day)}_'
        '${two(dt.hour)}${two(dt.minute)}${two(dt.second)}';
  }

  /// "Apr 28, 2026 · 3:30 PM" — for UI labels (no intl dependency).
  static String displayDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = dt.toLocal();
    final h12 = ((local.hour + 11) % 12) + 1;
    final ampm = local.hour >= 12 ? 'PM' : 'AM';
    final mm = local.minute.toString().padLeft(2, '0');
    return '${months[local.month - 1]} ${local.day}, ${local.year} · $h12:$mm $ampm';
  }
}
