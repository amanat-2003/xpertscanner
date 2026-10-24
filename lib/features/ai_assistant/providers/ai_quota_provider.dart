import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/logger/app_logger.dart';
import '../models/ai_quota.dart';
import '../repository/ai_chat_repository.dart';

/// Holds the user's daily free AI usage for the chat screen.
///
/// The server is the enforcer; this only mirrors the `users` row so the
/// chip and input lock update instantly. It is re-read on open and on any
/// failed request, which also picks up the server's refunds.
class AiQuotaProvider extends ChangeNotifier {
  final AiChatRepository _repo;

  AiQuota? _quota;
  Timer? _midnightTimer;
  bool _disposed = false;

  AiQuotaProvider(this._repo) {
    refresh();
  }

  /// False until the first read succeeds, so the UI never locks on a guess.
  bool get isLoaded => _quota != null;

  int get remaining => _quota?.remainingOn(DateTime.now().toUtc()) ??
      AppConstants.aiDailyRequestLimit;

  bool get isExhausted => isLoaded && remaining == 0;

  /// When the counter resets, in the user's local time.
  DateTime get nextResetLocal =>
      AiQuota.nextResetUtc(DateTime.now().toUtc()).toLocal();

  Future<void> refresh() async {
    try {
      final quota = await _repo.fetchQuota();
      if (_disposed) return; // The chat screen was closed mid-request.
      _quota = quota;
      _scheduleMidnightUnlock();
      notifyListeners();
    } catch (e) {
      logger.logRed('AiQuotaProvider: Failed to read AI quota: $e');
    }
  }

  /// Optimistic +1 when a message is sent.
  void markRequestSent() {
    final quota = _quota;
    if (quota == null) return;
    _quota = quota.afterRequest(DateTime.now().toUtc());
    notifyListeners();
  }

  /// A stale date reads as 0 used, so waking at UTC midnight is enough to
  /// unlock a chat the user left open overnight.
  void _scheduleMidnightUnlock() {
    _midnightTimer?.cancel();
    final now = DateTime.now().toUtc();
    _midnightTimer = Timer(AiQuota.nextResetUtc(now).difference(now), () {
      notifyListeners();
      _scheduleMidnightUnlock();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _midnightTimer?.cancel();
    super.dispose();
  }
}
