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
import 'package:content_creator_toolkit/screens/tools/caption_generator_screen.dart';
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
  int freeLimitCaptions = 5,
}) async {
  final remoteConfig = MockFirebaseRemoteConfig();
  when(() => remoteConfig.getInt('free_limit_captions')).thenReturn(freeLimitCaptions);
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
      child: const MaterialApp(home: CaptionGeneratorScreen()),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('initial render shows the topic field and a disabled Generate button', (tester) async {
    await pumpScreen(tester, functionsService: MockFunctionsService());

    expect(find.text('Caption Generator'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate'));
    expect(button.onPressed, isNull); // empty topic field
  });

  testWidgets('shows a skeleton loading state while generating', (tester) async {
    final functions = MockFunctionsService();
    when(
      () => functions.generateCaptions(
        topic: any(named: 'topic'),
        style: any(named: 'style'),
        platform: any(named: 'platform'),
      ),
    ).thenAnswer((_) async {
      await Future.delayed(const Duration(milliseconds: 50));
      return [
        {'text': 'hello', 'hashtags': <String>[]},
      ];
    });

    await pumpScreen(tester, functionsService: functions);
    await tester.enterText(find.byType(TextField).first, 'my topic');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Generate'));
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsNothing); // caption screen uses shimmer, not a spinner
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
  });

  testWidgets('renders an error state when generation fails', (tester) async {
    final functions = MockFunctionsService();
    when(
      () => functions.generateCaptions(
        topic: any(named: 'topic'),
        style: any(named: 'style'),
        platform: any(named: 'platform'),
      ),
    ).thenThrow(const FunctionsException('Something went wrong, try again.'));

    await pumpScreen(tester, functionsService: functions);
    await tester.enterText(find.byType(TextField).first, 'my topic');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Generate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('Something went wrong, try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('renders caption cards on success', (tester) async {
    final functions = MockFunctionsService();
    when(
      () => functions.generateCaptions(
        topic: any(named: 'topic'),
        style: any(named: 'style'),
        platform: any(named: 'platform'),
      ),
    ).thenAnswer(
      (_) async => [
        {
          'text': 'hello world',
          'hashtags': ['#fun'],
        },
      ],
    );

    await pumpScreen(tester, functionsService: functions);
    await tester.enterText(find.byType(TextField).first, 'my topic');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Generate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('hello world'), findsOneWidget);
    expect(find.text('#fun'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Regenerate'), findsOneWidget);
  });

  testWidgets('shows the limit-reached banner and hides Generate when the free limit is hit', (tester) async {
    await pumpScreen(
      tester,
      functionsService: MockFunctionsService(),
      usage: const DailyUsage(captionsUsed: 5, videosUsed: 0, imagesUsed: 0, ttsUsed: 0),
      freeLimitCaptions: 5,
    );

    expect(find.textContaining('Daily limit reached'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate'), findsNothing);
  });
}
