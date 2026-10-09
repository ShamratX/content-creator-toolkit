import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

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
import 'package:content_creator_toolkit/services/storage_service.dart';

import '../helpers/fake_video_player_platform.dart';

class MockUser extends Mock implements User {}

class MockFunctionsService extends Mock implements FunctionsService {}

class MockFirestoreService extends Mock implements FirestoreService {}

class MockFirebaseRemoteConfig extends Mock implements FirebaseRemoteConfig {}

class MockStorageService extends Mock implements StorageService {}

Future<void> pumpScreen(
  WidgetTester tester, {
  FunctionsService? functionsService,
  FirestoreService? firestoreService,
  StorageService? storageService,
  Future<File?> Function()? pickAudio,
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

  final user = MockUser();
  when(() => user.uid).thenReturn('u1');

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(user)),
        userModelProvider.overrideWith((ref) => Stream.value(null)),
        dailyUsageProvider.overrideWith((ref) => Stream.value(usage)),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        remoteConfigReadyProvider.overrideWithValue(RemoteConfigService(remoteConfig: remoteConfig)),
        functionsServiceProvider.overrideWithValue(functionsService ?? MockFunctionsService()),
        firestoreServiceProvider.overrideWithValue(firestoreService ?? MockFirestoreService()),
        adsEnabledProvider.overrideWithValue(false),
        storageServiceProvider.overrideWithValue(storageService ?? MockStorageService()),
        pickAudioProvider.overrideWithValue(pickAudio ?? () async => null),
      ],
      child: const MaterialApp(home: PromptToVideoScreen()),
    ),
  );
  // In the app the auth stream is already live; keep it alive here too.
  ProviderScope.containerOf(tester.element(find.byType(PromptToVideoScreen))).listen(authStateProvider, (_, _) {});
  await tester.pump();
}

void stubStart(MockFunctionsService functions, Future<String> Function() answer) {
  when(
    () => functions.startVideoJob(
      prompt: any(named: 'prompt'),
      duration: any(named: 'duration'),
      style: any(named: 'style'),
      musicChoice: any(named: 'musicChoice'),
      customMusicPath: any(named: 'customMusicPath'),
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
  setUpAll(() => registerFallbackValue(File('fallback')));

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
        customMusicPath: any(named: 'customMusicPath'),
      ),
    ).called(2);
  });

  testWidgets('shows the limit-reached banner when the free limit is hit', (tester) async {
    await pumpScreen(tester, usage: const DailyUsage(captionsUsed: 0, videosUsed: 1, imagesUsed: 0, ttsUsed: 0));

    expect(find.textContaining('Daily limit reached'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate Video'), findsNothing);
  });

  group('"Upload my own" music (§5)', () {
    Future<void> chooseUploadOwn(WidgetTester tester) async {
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upload my own').last);
      await tester.pumpAndSettle();
    }

    testWidgets('uploads the picked file and passes its path to startVideoJob', (tester) async {
      final dir = Directory.systemTemp.createTempSync('music_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final song = File('${dir.path}/my_song.mp3')..writeAsBytesSync(List.filled(1024, 1));

      final functions = MockFunctionsService();
      final firestore = MockFirestoreService();
      final storage = MockStorageService();
      stubStart(functions, () async => 'job-1');
      when(() => firestore.watchVideoJob('job-1')).thenAnswer((_) => Stream.value({'status': 'queued'}));
      when(
        () => storage.uploadAudio(
          uid: 'u1',
          file: any(named: 'file'),
          fileName: any(named: 'fileName'),
          onComplete: any(named: 'onComplete'),
          onError: any(named: 'onError'),
        ),
      ).thenAnswer((invocation) {
        (invocation.namedArguments[#onComplete] as void Function(String))('users/u1/audio_uploads/music_1.mp3');
        return const Stream.empty();
      });

      await pumpScreen(
        tester,
        functionsService: functions,
        firestoreService: firestore,
        storageService: storage,
        pickAudio: () async => song,
      );
      await chooseUploadOwn(tester);
      // file.length() is real file IO; give it real time to finish.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      expect(find.text('my_song.mp3'), findsOneWidget);

      await enterPromptAndGenerate(tester);
      await tester.pump();

      verify(
        () => functions.startVideoJob(
          prompt: 'a dog on a beach',
          duration: 15,
          style: 'Cinematic',
          musicChoice: 'Upload my own',
          customMusicPath: 'users/u1/audio_uploads/music_1.mp3',
        ),
      ).called(1);
    });

    testWidgets('cancelling the picker keeps the previous music choice', (tester) async {
      await pumpScreen(tester);
      await chooseUploadOwn(tester);

      final field = tester.widget<DropdownButtonFormField<String>>(find.byType(DropdownButtonFormField<String>));
      expect(field.initialValue, 'Upbeat');
      expect(find.text('Upbeat'), findsOneWidget);
    });
  });

  group('finished video', () {
    late FakeVideoPlayerPlatform player;

    setUp(() {
      player = FakeVideoPlayerPlatform(duration: const Duration(seconds: 12));
      VideoPlayerPlatform.instance = player;
    });

    Future<MockFunctionsService> pumpDone(WidgetTester tester) async {
      final functions = MockFunctionsService();
      final firestore = MockFirestoreService();
      stubStart(functions, () async => 'job-1');
      when(() => firestore.watchVideoJob('job-1'))
          .thenAnswer((_) => Stream.value({'status': 'done', 'outputUrl': 'https://example.com/v.mp4'}));
      await pumpScreen(tester, functionsService: functions, firestoreService: firestore);
      await enterPromptAndGenerate(tester);
      await tester.pumpAndSettle();
      return functions;
    }

    void stubTrim(MockFunctionsService functions, Future<String> Function() answer) {
      when(
        () => functions.trimVideo(
          jobId: any(named: 'jobId'),
          startSeconds: any(named: 'startSeconds'),
          endSeconds: any(named: 'endSeconds'),
        ),
      ).thenAnswer((_) => answer());
    }

    testWidgets('shows Share, Download, Trim and Regenerate', (tester) async {
      await pumpDone(tester);

      for (final label in ['Share', 'Download', 'Trim', 'Regenerate']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(player.created.single.toString(), 'https://example.com/v.mp4');
    });

    testWidgets('Trim sends the chosen range and switches to the trimmed copy', (tester) async {
      final functions = await pumpDone(tester);
      stubTrim(functions, () async => 'https://example.com/trimmed.mp4');

      await tester.tap(find.text('Trim'));
      await tester.pumpAndSettle();
      expect(find.text('0:00 – 0:12'), findsOneWidget);

      // Drag the start thumb to the right, then save.
      final slider = find.byType(RangeSlider);
      final startThumb = tester.getTopLeft(slider) + Offset(24, tester.getSize(slider).height / 2);
      await tester.dragFrom(startThumb, const Offset(100, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save trimmed copy'));
      await tester.pumpAndSettle();

      final captured = verify(
        () => functions.trimVideo(
          jobId: 'job-1',
          startSeconds: captureAny(named: 'startSeconds'),
          endSeconds: captureAny(named: 'endSeconds'),
        ),
      ).captured;
      expect(captured[0] as double, greaterThan(0));
      expect(captured[1] as double, 12);
      expect(player.seeks, isNotEmpty);
      expect(player.created.last.toString(), 'https://example.com/trimmed.mp4');
      expect(find.text('Trimmed copy saved to your Library'), findsOneWidget);
    });

    testWidgets('a failed trim keeps the sheet open with the error', (tester) async {
      final functions = await pumpDone(tester);
      stubTrim(functions, () async => throw const FunctionsException("This video isn't ready to trim yet."));

      await tester.tap(find.text('Trim'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save trimmed copy'));
      await tester.pumpAndSettle();

      expect(find.text("This video isn't ready to trim yet."), findsOneWidget);
      expect(find.text('Save trimmed copy'), findsOneWidget);
    });
  });
}
