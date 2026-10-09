import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

import 'functions_service.dart';

const kPremiumMonthlyProductId = 'toolkit_premium_monthly'; // §9

/// Wraps `in_app_purchase` + server-side verification (§9). The client
/// never unlocks Premium itself — it only triggers the purchase flow and
/// hands the resulting purchase token to `verifyAndActivateSubscription`,
/// which is the actual source of truth for `subscriptionStatus`.
class SubscriptionService {
  SubscriptionService({InAppPurchase? inAppPurchase, FunctionsService? functionsService})
    : _iap = inAppPurchase ?? InAppPurchase.instance,
      _functions = functionsService ?? FunctionsService();

  final InAppPurchase _iap;
  final FunctionsService _functions;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  Future<bool> isAvailable() => _iap.isAvailable();

  Future<ProductDetails?> fetchPremiumProduct() async {
    final response = await _iap.queryProductDetails({kPremiumMonthlyProductId});
    if (response.notFoundIDs.isNotEmpty || response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  void listenForPurchaseUpdates({
    required void Function() onPending,
    required void Function() onActivated,
    required void Function(String error) onError,
  }) {
    _subscription?.cancel();
    _subscription = _iap.purchaseStream.listen((purchases) async {
      for (final purchase in purchases) {
        if (purchase.status == PurchaseStatus.pending) {
          onPending();
        } else if (purchase.status == PurchaseStatus.error) {
          onError(purchase.error?.message ?? 'Purchase failed.');
        } else if (purchase.status == PurchaseStatus.purchased || purchase.status == PurchaseStatus.restored) {
          try {
            await _functions.verifyAndActivateSubscription(purchase.verificationData.serverVerificationData);
            onActivated();
          } catch (_) {
            onError('We couldn\'t confirm this purchase yet — it may take a moment.');
          } finally {
            if (purchase.pendingCompletePurchase) {
              await _iap.completePurchase(purchase);
            }
          }
        }
      }
    });
  }

  Future<void> buyPremium(ProductDetails product) {
    final purchaseParam = PurchaseParam(productDetails: product);
    return _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  void dispose() {
    _subscription?.cancel();
  }
}
