import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/services/connectivity_service.dart';

class MockConnectivity extends Mock implements Connectivity {}

void main() {
  late MockConnectivity connectivity;
  late ConnectivityService service;

  setUp(() {
    connectivity = MockConnectivity();
    service = ConnectivityService(connectivity: connectivity);
  });

  test('isOnlineNow is true when any result is not none', () async {
    when(() => connectivity.checkConnectivity()).thenAnswer((_) async => [ConnectivityResult.wifi]);
    expect(await service.isOnlineNow(), true);
  });

  test('isOnlineNow is false when every result is none', () async {
    when(() => connectivity.checkConnectivity()).thenAnswer((_) async => [ConnectivityResult.none]);
    expect(await service.isOnlineNow(), false);
  });

  test('watchIsOnline maps the connectivity stream to booleans', () {
    when(() => connectivity.onConnectivityChanged).thenAnswer(
      (_) => Stream.fromIterable([
        [ConnectivityResult.mobile],
        [ConnectivityResult.none],
      ]),
    );

    expect(service.watchIsOnline(), emitsInOrder([true, false]));
  });
}
