import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/models/usage_model.dart';
import 'package:content_creator_toolkit/models/user_model.dart';
import 'package:content_creator_toolkit/providers/ads_provider.dart';
import 'package:content_creator_toolkit/providers/auth_provider.dart';
import 'package:content_creator_toolkit/providers/connectivity_provider.dart';
import 'package:content_creator_toolkit/providers/remote_config_provider.dart';
import 'package:content_creator_toolkit/providers/service_providers.dart';
import 'package:content_creator_toolkit/providers/usage_provider.dart';
import 'package:content_creator_toolkit/screens/tools/text_to_speech_screen.dart';
import 'package:content_creator_toolkit/services/functions_exception.dart';
import 'package:content_creator_toolkit/services/functions_service.dart';
import 'package:content_creator_toolkit/services/remote_config_service.dart';

class MockUser extends Mock implements User {}

class MockFunctionsService extends Mock implements FunctionsService {}

class MockFirebaseRemoteConfig extends Mock implements FirebaseRemoteConfig {}

UserModel _freeUser() => UserModel(
  uid: 'u1',
  email: 'a@b.com',
  displayName: 'Tester',
  isGuest: false,
  subscriptionStatus: SubscriptionStatus.free,
  subscriptionExpiresAt: null,
  createdAt: DateTime(2026, 1, 1),
);

Future<void> pumpScreen(
  WidgetTester tester, {
  required FunctionsService functionsService,
  DailyUsage usage = DailyUsage.empty,
  int freeLimitTts = 5,
}) async {
  final remoteConfig = MockFirebaseRemoteConfig();
  when(() => remoteConfig.getInt('free_limit_tts')).thenReturn(freeLimitTts);
  final remoteConfigService = RemoteConfigService(remoteConfig: remoteConfig);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(MockUser())),
        userModelProvider.overrideWith((ref) => Stream.value(_freeUser())),
        dailyUsageProvider.overrideWith((ref) => Stream.value(usage)),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        remoteConfigReadyProvider.overrideWithValue(remoteConfigService),
        functionsServiceProvider.overrideWithValue(functionsService),
        adsEnabledProvider.overrideWithValue(false),
      ],
      child: const MaterialApp(home: TextToSpeechScreen()),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('initial render shows the text field and a disabled Generate Audio button', (tester) async {
    await pumpScreen(tester, functionsService: MockFunctionsService());

    expect(find.text('Text to Speech'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate Audio'));
    expect(button.onPressed, isNull);
  });

  testWidgets('Generate Audio enables once text is entered', (tester) async {
    await pumpScreen(tester, functionsService: MockFunctionsService());

    await tester.enterText(find.byType(TextField).first, 'hello world');
    await tester.pump();

    final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate Audio'));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('renders an error state when generation fails', (tester) async {
    final functions = MockFunctionsService();
    when(
      () => functions.generateSpeech(
        text: any(named: 'text'),
        languageCode: any(named: 'languageCode'),
        voiceId: any(named: 'voiceId'),
        speed: any(named: 'speed'),
        pitch: any(named: 'pitch'),
      ),
    ).thenThrow(const FunctionsException('Something went wrong, try again.'));

    await pumpScreen(tester, functionsService: functions);
    await tester.enterText(find.byType(TextField).first, 'hello world');
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Generate Audio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Audio'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('Something went wrong, try again.'), findsOneWidget);
  });

  testWidgets('renders the audio player card on success', (tester) async {
    final functions = MockFunctionsService();
    when(
      () => functions.generateSpeech(
        text: any(named: 'text'),
        languageCode: any(named: 'languageCode'),
        voiceId: any(named: 'voiceId'),
        speed: any(named: 'speed'),
        pitch: any(named: 'pitch'),
      ),
    ).thenAnswer((_) async => 'https://example.com/audio.mp3');

    await pumpScreen(tester, functionsService: functions);
    await tester.enterText(find.byType(TextField).first, 'hello world');
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Generate Audio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Audio'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('shows the limit-reached banner when the free limit is hit', (tester) async {
    await pumpScreen(
      tester,
      functionsService: MockFunctionsService(),
      usage: const DailyUsage(captionsUsed: 0, videosUsed: 0, imagesUsed: 0, ttsUsed: 5),
      freeLimitTts: 5,
    );

    expect(find.textContaining('Daily limit reached'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate Audio'), findsNothing);
  });
}
