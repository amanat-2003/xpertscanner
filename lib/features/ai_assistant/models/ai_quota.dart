import '../../../core/constants/app_constants.dart';

/// Snapshot of a user's free AI usage, as stored in `public.users`.
///
/// The server resets the counter lazily (on the first request of a new UTC
/// day), so a stored count with a stale date must be read as 0 here.
class AiQuota {
  final int usedToday;

  /// UTC calendar day (`YYYY-MM-DD`) the stored count belongs to.
  final String lastResetDate;

  const AiQuota({required this.usedToday, required this.lastResetDate});

  factory AiQuota.fromJson(Map<String, dynamic> json) => AiQuota(
        usedToday: json['free_ai_requests_used_today'] as int? ?? 0,
        lastResetDate: json['free_ai_last_reset_date'] as String? ?? '',
      );

  static String _utcDay(DateTime nowUtc) =>
      nowUtc.toIso8601String().split('T').first;

  int usedOn(DateTime nowUtc) =>
      lastResetDate == _utcDay(nowUtc) ? usedToday : 0;

  int remainingOn(DateTime nowUtc) =>
      (AppConstants.aiDailyRequestLimit - usedOn(nowUtc))
          .clamp(0, AppConstants.aiDailyRequestLimit);

  /// Mirrors the server's increment so the UI updates before the next read.
  AiQuota afterRequest(DateTime nowUtc) => AiQuota(
        usedToday: usedOn(nowUtc) + 1,
        lastResetDate: _utcDay(nowUtc),
      );

  /// Next UTC midnight, when the counter starts over.
  static DateTime nextResetUtc(DateTime nowUtc) =>
      DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day + 1);
}
