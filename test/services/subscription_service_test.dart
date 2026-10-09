import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/services/functions_service.dart';
import 'package:content_creator_toolkit/services/subscription_service.dart';

class MockInAppPurchase extends Mock implements InAppPurchase {}

class MockFunctionsService extends Mock implements FunctionsService {}

ProductDetails _product() => ProductDetails(
  id: kPremiumMonthlyProductId,
  title: 'Premium',
  description: 'Premium plan',
  price: '\$4.99',
  rawPrice: 4.99,
  currencyCode: 'USD',
);

PurchaseDetails _purchase(PurchaseStatus status, {bool pending = false}) => PurchaseDetails(
  productID: kPremiumMonthlyProductId,
  verificationData: PurchaseVerificationData(
    localVerificationData: 'local',
    serverVerificationData: 'server-token',
    source: 'google_play',
  ),
  transactionDate: '0',
  status: status,
)..pendingCompletePurchase = pending;

void main() {
  late MockInAppPurchase iap;
  late MockFunctionsService functions;
  late SubscriptionService service;

  setUp(() {
    iap = MockInAppPurchase();
    functions = MockFunctionsService();
    service = SubscriptionService(inAppPurchase: iap, functionsService: functions);
  });

  tearDown(() => service.dispose());

  test('fetchPremiumProduct returns null when the product id is not found', () async {
    when(() => iap.queryProductDetails({kPremiumMonthlyProductId}))
        .thenAnswer((_) async => ProductDetailsResponse(productDetails: [], notFoundIDs: [kPremiumMonthlyProductId]));

    expect(await service.fetchPremiumProduct(), isNull);
  });

  test('fetchPremiumProduct returns the product when found', () async {
    when(() => iap.queryProductDetails({kPremiumMonthlyProductId}))
        .thenAnswer((_) async => ProductDetailsResponse(productDetails: [_product()], notFoundIDs: []));

    final product = await service.fetchPremiumProduct();
    expect(product?.id, kPremiumMonthlyProductId);
  });

  test('a purchased update verifies server-side and completes the purchase', () async {
    final purchase = _purchase(PurchaseStatus.purchased, pending: true);
    when(() => iap.purchaseStream).thenAnswer((_) => Stream.value([purchase]));
    when(() => functions.verifyAndActivateSubscription('server-token'))
        .thenAnswer((_) async => {'subscriptionStatus': 'premium'});
    when(() => iap.completePurchase(purchase)).thenAnswer((_) async {});

    var activated = false;
    service.listenForPurchaseUpdates(onPending: () {}, onActivated: () => activated = true, onError: (_) {});

    await Future.delayed(Duration.zero);
    await Future.delayed(Duration.zero);

    expect(activated, true);
    verify(() => functions.verifyAndActivateSubscription('server-token')).called(1);
    verify(() => iap.completePurchase(purchase)).called(1);
  });

  test('an error update calls onError with the platform message', () async {
    final purchase = _purchase(PurchaseStatus.error);
    purchase.error = IAPError(source: 'google_play', code: 'x', message: 'card declined');
    when(() => iap.purchaseStream).thenAnswer((_) => Stream.value([purchase]));

    String? errorMessage;
    service.listenForPurchaseUpdates(
      onPending: () {},
      onActivated: () {},
      onError: (message) => errorMessage = message,
    );

    await Future.delayed(Duration.zero);

    expect(errorMessage, 'card declined');
  });
}
