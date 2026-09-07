import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/repository/app_config_repository.dart';
import '../models/purchase_error.dart';
import '../models/subscription_plan.dart';
import '../repository/premium_repository.dart';

/// Manages subscription state and exposes purchase / restore actions to the UI.
///
/// Initialised once at app startup via [initialize]. UI widgets read [isPro],
/// [plans], [isLoading], and [lastError]. Actions: [purchase], [restore].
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
  List<SubscriptionPlan> _plans = [];
  SubscriptionPlan? _selectedPlan;
  PurchaseError? _lastError;

  /// ID of the currently active subscription product, if any.
  String? _activeProductId;

  // ── Public getters ─────────────────────────────────────────────────────────

  bool get isPro => _isPro;
  bool get paywallEnabled => _paywallEnabled;
  bool get isLoading => _isLoading;
  List<SubscriptionPlan> get plans => _plans;
  SubscriptionPlan? get selectedPlan => _selectedPlan;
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
      await _loadOfferings();
      await _refreshCustomerInfo();
    } catch (_) {
      // Startup failure: leave isPro = false and plans = [].
    }
  }

  // ── User actions ───────────────────────────────────────────────────────────

  /// Pre-select a plan card on the paywall.
  void selectPlan(SubscriptionPlan plan) {
    _selectedPlan = plan;
    notifyListeners();
  }

  /// Purchase the currently [selectedPlan] via Google Play.
  ///
  /// Cancellation ([PurchaseErrorType.cancelled]) is silent.
  /// All other errors are surfaced via [lastError].
  Future<void> purchase() async {
    if (_selectedPlan == null || _isLoading) return;
    _setLoading(true);

    try {
      final info = await _repo.purchase(_selectedPlan!.package);
      _applyCustomerInfo(info);
      _clearError();
    } on PurchaseError catch (e) {
      // User cancelled — reset loading state quietly.
      if (e.type != PurchaseErrorType.cancelled) _setError(e);
    } finally {
      _setLoading(false);
    }
  }

  /// Restore previous purchases (reinstall / device swap).
  Future<void> restore() async {
    if (_isLoading) return;
    _setLoading(true);

    final wasProBefore = _isPro;
    try {
      final info = await _repo.restorePurchases();
      _applyCustomerInfo(info);

      // If the user was already free and restore found nothing, inform them.
      if (!_isPro && !wasProBefore) {
        _setError(
          const PurchaseError(
            type: PurchaseErrorType.noPreviousPurchases,
            userMessage: 'No previous purchases found.',
          ),
        );
      } else {
        _clearError();
      }
    } on PurchaseError catch (e) {
      _setError(e);
    } finally {
      _setLoading(false);
    }
  }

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

  Future<void> _loadOfferings() async {
    final packages = await _repo.fetchPackages();
    _plans = _buildPlans(packages);
    _selectedPlan = _plans.isEmpty
        ? null
        : _plans.firstWhere((p) => p.isRecommended, orElse: () => _plans.first);
  }

  Future<void> _refreshCustomerInfo() async {
    final info = await _repo.getCustomerInfo();
    _applyCustomerInfo(info);
  }

  List<SubscriptionPlan> _buildPlans(List<Package> packages) {
    // Use weekly price as savings baseline for monthly/yearly.
    final weekly = packages
        .where((p) => p.packageType == PackageType.weekly)
        .firstOrNull;

    // Canonical display order.
    const order = [
      PackageType.weekly,
      PackageType.monthly,
      PackageType.sixMonth,
      PackageType.annual,
      PackageType.lifetime,
    ];
    final sorted = [...packages]
      ..sort(
        (a, b) {
          final indexA = order.indexOf(a.packageType);
          final indexB = order.indexOf(b.packageType);
          // Put unknown/custom packages at the end.
          final weightA = indexA == -1 ? 999 : indexA;
          final weightB = indexB == -1 ? 999 : indexB;
          return weightA.compareTo(weightB);
        },
      );

    return sorted
        .map((p) => SubscriptionPlan.fromPackage(p, weeklyBaseline: weekly))
        .toList();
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
