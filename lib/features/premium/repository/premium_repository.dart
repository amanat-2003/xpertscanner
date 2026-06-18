import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import '../models/purchase_error.dart';

/// Pure data layer for RevenueCat.
///
/// Every method either returns a value or throws a typed [PurchaseError].
/// No BuildContext, no ChangeNotifier — only SDK calls.
class PremiumRepository {
  /// Configure the RevenueCat SDK. Must be called once before any other method.
  ///
  /// Pass [userId] (e.g. Supabase UID) to sync entitlements across devices.
  /// Omit on anonymous / pre-login startup — RC assigns its own anonymous ID.
  Future<void> initialize(String apiKey, {String? userId}) async {
    try {
      final config = PurchasesConfiguration(apiKey);
      if (userId != null) config.appUserID = userId;
      await Purchases.configure(config);
    } on PlatformException catch (e) {
      throw PurchaseError.fromException(e);
    }
  }

  /// Fetch the current [CustomerInfo] to determine active entitlements.
  Future<CustomerInfo> getCustomerInfo() async {
    try {
      return await Purchases.getCustomerInfo();
    } on PlatformException catch (e) {
      throw PurchaseError.fromException(e);
    }
  }

  /// Returns all packages from the RevenueCat `default` offering.
  /// Returns an empty list when no current offering is configured in the RC
  /// dashboard — the paywall shows a "Plans unavailable" message in that case.
  Future<List<Package>> fetchPackages() async {
    try {
      final offerings = await Purchases.getOfferings();
      return offerings.current?.availablePackages ?? [];
    } on PlatformException catch (e) {
      throw PurchaseError.fromException(e);
    }
  }

  /// Start a Google Play purchase flow for [pkg].
  /// Throws [PurchaseError] with [PurchaseErrorType.cancelled] if the user
  /// dismisses the billing sheet without completing payment.
  Future<CustomerInfo> purchase(Package pkg) async {
    try {
      final result = await Purchases.purchase(PurchaseParams.package(pkg));
      return result.customerInfo;
    } on PlatformException catch (e) {
      throw PurchaseError.fromException(e);
    }
  }

  /// Restore purchases for the current user (e.g. after reinstall).
  Future<CustomerInfo> restorePurchases() async {
    try {
      return await Purchases.restorePurchases();
    } on PlatformException catch (e) {
      throw PurchaseError.fromException(e);
    }
  }
}
