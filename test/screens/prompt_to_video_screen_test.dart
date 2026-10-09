import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:content_creator_toolkit/models/usage_model.dart';
import 'package:content_creator_toolkit/providers/ads_provider.dart';
import 'package:content_creator_toolkit/providers/auth_provider.dart';
import 'package:content_creator_toolkit/providers/connectivity_provider.dart';
import 'package:content_creator_toolkit/providers/remote_config_provider.dart';
import 'package:content_creator_toolkit/providers/service_providers.dart';
import 'package:content_creator_toolkit/providers/usage_provider.dart';
import 'package:content_creator_toolkit/screens/tools/prompt_to_video_screen.dart';
import 'package:content_creator_toolkit/services/firestore_service.dart';
import 'package:content_creator_toolkit/services/functions_exception.dart';
import 'package:content_creator_toolkit/services/functions_service.dart';
import 'package:content_creator_toolkit/services/remote_config_service.dart';

class MockUser extends Mock implements User {}

class MockFunctionsService extends Mock implements FunctionsService {}

class MockFirestoreService extends Mock implements FirestoreService {}

class MockFirebaseRemoteConfig extends Mock implements FirebaseRemoteConfig {}

Future<void> pumpScreen(
  WidgetTester tester, {
  FunctionsService? functionsService,
  FirestoreService? firestoreService,
  bool apisEnabled = true,
  DailyUsage usage = DailyUsage.empty,
  int freeLimitVideos = 1,
}) async {
  // Tall phone-shaped surface so the whole form is built (ListView is lazy).
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final remoteConfig = MockFirebaseRemoteConfig();
  when(() => remoteConfig.getBool('apis_enabled')).thenReturn(apisEnabled);
  when(() => remoteConfig.getInt('free_limit_videos')).thenReturn(freeLimitVideos);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(MockUser())),
        userModelProvider.overrideWith((ref) => Stream.value(null)),
        dailyUsageProvider.overrideWith((ref) => Stream.value(usage)),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        remoteConfigReadyProvider.overrideWithValue(RemoteConfigService(remoteConfig: remoteConfig)),
        functionsServiceProvider.overrideWithValue(functionsService ?? MockFunctionsService()),
        firestoreServiceProvider.overrideWithValue(firestoreService ?? MockFirestoreService()),
        adsEnabledProvider.overrideWithValue(false),
      ],
      child: const MaterialApp(home: PromptToVideoScreen()),
    ),
  );
  await tester.pump();
}

void stubStart(MockFunctionsService functions, Future<String> Function() answer) {
  when(
    () => functions.startVideoJob(
      prompt: any(named: 'prompt'),
      duration: any(named: 'duration'),
      style: any(named: 'style'),
      musicChoice: any(named: 'musicChoice'),
    ),
  ).thenAnswer((_) => answer());
}

Future<void> enterPromptAndGenerate(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'a dog on a beach');
  await tester.pump();
  await tester.tap(find.widgetWithText(ElevatedButton, 'Generate Video'));
  await tester.pump();
}

void main() {
  testWidgets('Phase 1 (apis_enabled=false) shows Coming Soon with Notify me', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpScreen(tester, apisEnabled: false);

    expect(find.text('Video generator — coming soon'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate Video'), findsNothing);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Notify me'));
    await tester.pumpAndSettle();
    expect(find.text('We\'ll let you know!'), findsOneWidget);
  });

  testWidgets('initial render shows the prompt field and a disabled Generate Video button', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Video Generator'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate Video'));
    expect(button.onPressed, isNull);
  });

  testWidgets('disables Generate Video while the job is being submitted', (tester) async {
    final functions = MockFunctionsService();
    stubStart(functions, () async {
      await Future.delayed(const Duration(milliseconds: 50));
      throw const FunctionsException('x');
    });

    await pumpScreen(tester, functionsService: functions);
    await enterPromptAndGenerate(tester);

    final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate Video'));
    expect(button.onPressed, isNull);
    await tester.pump(const Duration(milliseconds: 60));
  });

  testWidgets('renders an error state when starting the job fails', (tester) async {
    final functions = MockFunctionsService();
    stubStart(functions, () async => throw const FunctionsException('Something went wrong, try again.'));

    await pumpScreen(tester, functionsService: functions);
    await enterPromptAndGenerate(tester);
    await tester.pump();

    expect(find.text('Something went wrong, try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('shows job progress once the job starts', (tester) async {
    final functions = MockFunctionsService();
    final firestore = MockFirestoreService();
    stubStart(functions, () async => 'job-1');
    when(() => firestore.watchVideoJob('job-1')).thenAnswer((_) => Stream.value({'status': 'generating'}));

    await pumpScreen(tester, functionsService: functions, firestoreService: firestore);
    await enterPromptAndGenerate(tester);
    await tester.pump();
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Generating your video…'), findsOneWidget);
  });

  testWidgets('a failed job shows its error with a working retry', (tester) async {
    final functions = MockFunctionsService();
    final firestore = MockFirestoreService();
    stubStart(functions, () async => 'job-1');
    when(() => firestore.watchVideoJob('job-1'))
        .thenAnswer((_) => Stream.value({'status': 'failed', 'error': 'Provider rejected the prompt.'}));

    await pumpScreen(tester, functionsService: functions, firestoreService: firestore);
    await enterPromptAndGenerate(tester);
    await tester.pump();
    await tester.pump();

    expect(find.text('Provider rejected the prompt.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    verify(
      () => functions.startVideoJob(
        prompt: any(named: 'prompt'),
        duration: any(named: 'duration'),
        style: any(named: 'style'),
        musicChoice: any(named: 'musicChoice'),
      ),
    ).called(2);
  });

  testWidgets('shows the limit-reached banner when the free limit is hit', (tester) async {
    await pumpScreen(tester, usage: const DailyUsage(captionsUsed: 0, videosUsed: 1, imagesUsed: 0, ttsUsed: 0));

    expect(find.textContaining('Daily limit reached'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate Video'), findsNothing);
  });
}
