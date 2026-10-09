import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/services/remote_config_service.dart';

class MockFirebaseRemoteConfig extends Mock implements FirebaseRemoteConfig {}

void main() {
  late MockFirebaseRemoteConfig remoteConfig;
  late RemoteConfigService service;

  setUpAll(() {
    registerFallbackValue(
      RemoteConfigSettings(fetchTimeout: const Duration(seconds: 10), minimumFetchInterval: Duration.zero),
    );
  });

  setUp(() {
    remoteConfig = MockFirebaseRemoteConfig();
    service = RemoteConfigService(remoteConfig: remoteConfig);
    when(() => remoteConfig.setConfigSettings(any())).thenAnswer((_) async {});
    when(() => remoteConfig.setDefaults(any())).thenAnswer((_) async {});
  });

  test('initialize sets safe defaults then fetches and activates', () async {
    when(() => remoteConfig.fetchAndActivate()).thenAnswer((_) async => true);

    await service.initialize();

    final defaults = verify(() => remoteConfig.setDefaults(captureAny())).captured.single as Map;
    expect(defaults['apis_enabled'], false);
    expect(defaults['premium_enabled'], false);
    verify(() => remoteConfig.fetchAndActivate()).called(1);
  });

  test('initialize does not throw when fetchAndActivate fails (network down)', () async {
    when(() => remoteConfig.fetchAndActivate()).thenThrow(Exception('network error'));

    await expectLater(service.initialize(), completes);
  });

  test('getters read through to the underlying FirebaseRemoteConfig', () {
    when(() => remoteConfig.getBool('apis_enabled')).thenReturn(true);
    when(() => remoteConfig.getBool('premium_enabled')).thenReturn(false);
    when(() => remoteConfig.getInt('free_limit_captions')).thenReturn(5);

    expect(service.apisEnabled, true);
    expect(service.premiumEnabled, false);
    expect(service.freeLimitCaptions, 5);
  });
}
