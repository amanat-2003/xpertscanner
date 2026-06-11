import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Category of purchase failure, used to pick the right UX response.
enum PurchaseErrorType {
  /// User tapped the back button / cancelled the Play billing sheet.
  cancelled,

  /// Device was offline or request timed out.
  networkError,

  /// User already owns this product and needs to restore instead.
  alreadySubscribed,

  /// Google Play returned an error unrelated to the user's action.
  storeProblem,

  /// Restore completed but no active subscription was found.
  noPreviousPurchases,

  /// Catch-all for any other RevenueCat / Play error.
  unknown,
}

/// Typed error thrown by [PremiumRepository].
/// All RevenueCat [PlatformException]s are mapped here before reaching the UI.
class PurchaseError {
  final PurchaseErrorType type;

  /// Ready-to-display message for a Snackbar. Empty for [PurchaseErrorType.cancelled].
  final String userMessage;

  const PurchaseError({required this.type, required this.userMessage});

  /// Convert a RevenueCat [PlatformException] into a typed [PurchaseError].
  factory PurchaseError.fromException(PlatformException e) {
    final code = PurchasesErrorHelper.getErrorCode(e);
    return switch (code) {
      PurchasesErrorCode.purchaseCancelledError => const PurchaseError(
          type: PurchaseErrorType.cancelled,
          userMessage: '',
        ),
      PurchasesErrorCode.networkError => const PurchaseError(
          type: PurchaseErrorType.networkError,
          userMessage: 'Check your connection and try again.',
        ),
      PurchasesErrorCode.productAlreadyPurchasedError ||
      PurchasesErrorCode.receiptAlreadyInUseError => const PurchaseError(
          type: PurchaseErrorType.alreadySubscribed,
          userMessage: 'Already subscribed — tap Restore to recover access.',
        ),
      PurchasesErrorCode.storeProblemError ||
      PurchasesErrorCode.purchaseNotAllowedError => const PurchaseError(
          type: PurchaseErrorType.storeProblem,
          userMessage: 'Play Store unavailable. Try again later.',
        ),
      _ => PurchaseError(
          type: PurchaseErrorType.unknown,
          userMessage: 'Something went wrong. Please try again.',
        ),
    };
  }
}
