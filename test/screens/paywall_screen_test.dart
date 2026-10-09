import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/models/user_model.dart';
import 'package:content_creator_toolkit/providers/auth_provider.dart';
import 'package:content_creator_toolkit/providers/service_providers.dart';
import 'package:content_creator_toolkit/screens/paywall/paywall_screen.dart';
import 'package:content_creator_toolkit/services/subscription_service.dart';

class MockSubscriptionService extends Mock implements SubscriptionService {}

ProductDetails _product() => ProductDetails(
  id: kPremiumMonthlyProductId,
  title: 'Premium',
  description: 'Premium plan',
  price: '\$4.99',
  rawPrice: 4.99,
  currencyCode: 'USD',
);

UserModel _user({required bool isGuest}) => UserModel(
  uid: 'u1',
  email: isGuest ? '' : 'a@b.com',
  displayName: 'Tester',
  isGuest: isGuest,
  subscriptionStatus: SubscriptionStatus.free,
  subscriptionExpiresAt: null,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  setUpAll(() => registerFallbackValue(_product()));

  late MockSubscriptionService subscription;
  late void Function(String) emitError;

  setUp(() {
    subscription = MockSubscriptionService();
    when(
      () => subscription.listenForPurchaseUpdates(
        onPending: any(named: 'onPending'),
        onActivated: any(named: 'onActivated'),
        onError: any(named: 'onError'),
      ),
    ).thenAnswer((invocation) {
      emitError = invocation.namedArguments[#onError] as void Function(String);
    });
  });

  Future<void> pumpScreen(WidgetTester tester, {bool isGuest = false}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subscriptionServiceProvider.overrideWithValue(subscription),
          userModelProvider.overrideWith((ref) => Stream.value(_user(isGuest: isGuest))),
        ],
        child: const MaterialApp(home: PaywallScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('initial render shows the benefits and the priced Upgrade button', (tester) async {
    when(() => subscription.fetchPremiumProduct()).thenAnswer((_) async => _product());
    await pumpScreen(tester);

    expect(find.text('Unlock everything'), findsOneWidget);
    expect(find.text('Upgrade — \$4.99/mo'), findsOneWidget);
  });

  testWidgets('shows a loading spinner while the purchase is starting', (tester) async {
    when(() => subscription.fetchPremiumProduct()).thenAnswer((_) async => _product());
    when(() => subscription.buyPremium(any())).thenAnswer((_) => Future.delayed(const Duration(milliseconds: 50)));
    await pumpScreen(tester);

    await tester.tap(find.text('Upgrade — \$4.99/mo'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 60));
  });

  testWidgets('shows the error from a failed purchase and re-enables the button', (tester) async {
    when(() => subscription.fetchPremiumProduct()).thenAnswer((_) async => _product());
    when(() => subscription.buyPremium(any())).thenAnswer((_) async {});
    await pumpScreen(tester);

    await tester.tap(find.text('Upgrade — \$4.99/mo'));
    await tester.pump();
    emitError('Purchase failed.');
    await tester.pump();

    expect(find.text('Purchase failed.'), findsOneWidget);
    expect(find.text('Upgrade — \$4.99/mo'), findsOneWidget);
  });

  testWidgets('disables Upgrade when billing has no product', (tester) async {
    when(() => subscription.fetchPremiumProduct()).thenAnswer((_) async => null);
    await pumpScreen(tester);

    final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Unavailable right now'));
    expect(button.onPressed, isNull);
  });

  testWidgets('a guest is asked to create an account before purchasing (§11)', (tester) async {
    when(() => subscription.fetchPremiumProduct()).thenAnswer((_) async => _product());
    await pumpScreen(tester, isGuest: true);

    expect(find.text('Create an account to upgrade'), findsOneWidget);
    expect(find.textContaining('Upgrade —'), findsNothing);
  });
}
