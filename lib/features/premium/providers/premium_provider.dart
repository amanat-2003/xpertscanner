import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/repository/app_config_repository.dart';
import '../models/purchase_error.dart';
import '../repository/premium_repository.dart';

/// Manages subscription state and exposes purchase / restore actions to the UI.
///
///
/// Initialised once at app startup via [initialize]. UI widgets read [isPro],
/// [isLoading], and [lastError].
///
/// To gate a feature behind Pro, call [requirePro] — it either runs [action]
/// immediately (Pro user) or pushes the paywall (free user).
class PremiumProvider extends ChangeNotifier {
  final PremiumRepository _repo;
  final AppConfigRepository _configRepo;

  PremiumProvider(this._repo, this._configRepo);

  // ── State ──────────────────────────────────────────────────────────────────

  bool _isPro = false;
  bool _paywallEnabled = false;
  bool _isLoading = false;
  PurchaseError? _lastError;

  /// ID of the currently active subscription product, if any.
  String? _activeProductId;

  // ── Public getters ─────────────────────────────────────────────────────────

  bool get isPro => _isPro;
  bool get paywallEnabled => _paywallEnabled;
  bool get isLoading => _isLoading;
  PurchaseError? get lastError => _lastError;
  String? get activeProductId => _activeProductId;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  /// Configure RevenueCat and load offerings + customer info.
  ///
  /// Called once from [App.build] via `..initialize()`.
  /// Failures are silently swallowed — [isPro] stays false (safe default) and
  /// the UI can still open the paywall; the RC SDK retries on next call.
  Future<void> initialize() async {
    try {
      _paywallEnabled = await _configRepo.fetchPaywallEnabled();
    } catch (_) {
      // Network failure: leave _paywallEnabled = false (free access).
    }

    try {
      // Use Test Store key in debug builds; real Android key in production.
      const isDebug = !bool.fromEnvironment('dart.vm.product');
      final key = isDebug
          ? AppConfig.revenueCatTestKey
          : AppConfig.revenueCatAndroidKey;
      await _repo.initialize(key);
      await _refreshCustomerInfo();
      Purchases.addCustomerInfoUpdateListener((info) {
        _applyCustomerInfo(info);
      });
    } catch (_) {
      // Startup failure: leave isPro = false.
    }
  }

  // ── User actions ───────────────────────────────────────────────────────────

  /// Clears [lastError] after the UI has displayed it.
  void clearError() => _clearError();

  /// Guard any Pro-only action.
  ///
  /// If the user is Pro, [action] fires immediately.
  /// If not, the paywall is pushed via [context].
  ///
  /// Usage:
  /// ```dart
  /// context.read<PremiumProvider>().requirePro(context, () => _exportPdf());
  /// ```
  void requirePro(BuildContext context, VoidCallback action) {
    if (!_paywallEnabled || _isPro) {
      action();
    } else {
      context.push(RoutePaths.paywall);
    }
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  Future<void> _refreshCustomerInfo() async {
    final info = await _repo.getCustomerInfo();
    _applyCustomerInfo(info);
  }

  void _applyCustomerInfo(CustomerInfo info) {
    _isPro = info.entitlements.active.containsKey('pro');
    _activeProductId = info.activeSubscriptions.firstOrNull;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(PurchaseError error) {
    _lastError = error;
    notifyListeners();
  }

  void _clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }
}
