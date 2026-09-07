import 'package:purchases_flutter/purchases_flutter.dart';

/// Display model wrapping a RevenueCat [Package] with pre-computed UI strings.
///
/// Build via [SubscriptionPlan.fromPackage]. All string formatting happens here
/// so widgets stay purely declarative.
class SubscriptionPlan {
  final Package package;
  final String title;

  /// Store product description
  final String description;

  /// Formatted price with billing period, e.g. "₹3,999/year".
  final String priceString;

  /// Effective per-day cost, e.g. "₹10.96/day".
  final String perDayPrice;

  /// Savings chip label relative to the weekly baseline, e.g. "Save 62%".
  /// Null for the weekly plan (it is the baseline).
  final String? savingsBadge;

  /// Free-trial label, e.g. "7-day free trial". Null when no trial applies.
  final String? trialLabel;

  /// True for the annual plan — pre-selected by default on the paywall.
  final bool isRecommended;

  const SubscriptionPlan({
    required this.package,
    required this.title,
    required this.description,
    required this.priceString,
    required this.perDayPrice,
    this.savingsBadge,
    this.trialLabel,
    required this.isRecommended,
  });

  /// Build from a RevenueCat [Package].
  ///
  /// Pass [weeklyBaseline] so monthly/yearly plans can show a savings %.
  static SubscriptionPlan fromPackage(
    Package pkg, {
    Package? weeklyBaseline,
  }) {
    final product = pkg.storeProduct;
    final type = pkg.packageType;

    return SubscriptionPlan(
      package: pkg,
      title: _title(type, product),
      description: product.description,
      priceString: '${product.priceString}${_priceSuffix(type)}',
      perDayPrice: _perDayPrice(product.price, type),
      savingsBadge: _savingsBadge(product.price, type, weeklyBaseline),
      trialLabel: _trialLabel(product),
      isRecommended: type == PackageType.annual,
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static String _title(PackageType type, StoreProduct product) => switch (type) {
        PackageType.weekly => 'Weekly',
        PackageType.monthly => 'Monthly',
        PackageType.sixMonth => '6 Months',
        PackageType.annual => 'Yearly',
        PackageType.lifetime => 'Lifetime',
        _ => product.title.isNotEmpty ? product.title : 'Plan',
      };

  static String _priceSuffix(PackageType type) => switch (type) {
        PackageType.weekly => '/week',
        PackageType.monthly => '/month',
        PackageType.sixMonth => '/6mo',
        PackageType.annual => '/year',
        PackageType.lifetime => '',
        _ => '',
      };

  static String _perDayPrice(double price, PackageType type) {
    if (type == PackageType.lifetime) return 'One-time payment';
    final days = switch (type) {
      PackageType.weekly => 7.0,
      PackageType.monthly => 30.0,
      PackageType.sixMonth => 180.0,
      PackageType.annual => 365.0,
      _ => 30.0,
    };
    return '₹${(price / days).toStringAsFixed(2)}/day';
  }

  /// Returns null if this IS the weekly plan or if savings would be negative.
  static String? _savingsBadge(
    double price,
    PackageType type,
    Package? weeklyBaseline,
  ) {
    if (type == PackageType.weekly || weeklyBaseline == null) return null;

    final weeklyPerDay = weeklyBaseline.storeProduct.price / 7.0;
    if (weeklyPerDay <= 0) return null;

    final days = type == PackageType.annual ? 365.0 : 30.0;
    final savings =
        ((weeklyPerDay - (price / days)) / weeklyPerDay * 100).round();
    return savings > 0 ? 'Save $savings%' : null;
  }

  /// Reads the RevenueCat introductory price to detect a zero-cost free trial.
  static String? _trialLabel(StoreProduct product) {
    final intro = product.introductoryPrice;
    if (intro == null || intro.price != 0) return null;

    // Convert period to days for a human-readable label.
    final days = switch (intro.periodUnit) {
      PeriodUnit.day => intro.periodNumberOfUnits,
      PeriodUnit.week => intro.periodNumberOfUnits * 7,
      _ => null,
    };
    return days != null ? '$days-day free trial' : null;
  }
}
