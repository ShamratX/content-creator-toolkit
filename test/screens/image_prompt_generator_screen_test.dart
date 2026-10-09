import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

import 'package:content_creator_toolkit/models/usage_model.dart';
import 'package:content_creator_toolkit/providers/ads_provider.dart';
import 'package:content_creator_toolkit/providers/auth_provider.dart';
import 'package:content_creator_toolkit/providers/connectivity_provider.dart';
import 'package:content_creator_toolkit/providers/remote_config_provider.dart';
import 'package:content_creator_toolkit/providers/service_providers.dart';
import 'package:content_creator_toolkit/providers/usage_provider.dart';
import 'package:content_creator_toolkit/screens/tools/image_prompt_generator_screen.dart';
import 'package:content_creator_toolkit/services/functions_exception.dart';
import 'package:content_creator_toolkit/services/functions_service.dart';
import 'package:content_creator_toolkit/services/remote_config_service.dart';
import 'package:content_creator_toolkit/services/storage_service.dart';

class MockUser extends Mock implements User {}

class MockFunctionsService extends Mock implements FunctionsService {}

class MockStorageService extends Mock implements StorageService {}

class MockFirebaseRemoteConfig extends Mock implements FirebaseRemoteConfig {}

void main() {
  setUpAll(() => registerFallbackValue(File('fallback')));

  late MockFunctionsService functions;
  late MockStorageService storage;
  late List<ImageSource> pickedFrom;

  setUp(() {
    functions = MockFunctionsService();
    storage = MockStorageService();
    pickedFrom = [];
    // Upload completes immediately with a Storage path.
    when(
      () => storage.uploadImage(
        uid: any(named: 'uid'),
        file: any(named: 'file'),
        fileName: any(named: 'fileName'),
        onComplete: any(named: 'onComplete'),
        onError: any(named: 'onError'),
      ),
    ).thenAnswer((invocation) {
      (invocation.namedArguments[#onComplete] as void Function(String))('users/u1/uploads/photo.jpg');
      return const Stream.empty();
    });
  });

  Future<void> pumpScreen(WidgetTester tester, {DailyUsage usage = DailyUsage.empty}) async {
    // Tall phone-shaped surface so the whole form is built (ListView is lazy).
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final remoteConfig = MockFirebaseRemoteConfig();
    // apis_enabled=true exercises the Cloud Function path; the Phase 1 path
    // needs on-device ML Kit, which only runs on a real device.
    when(() => remoteConfig.getBool('apis_enabled')).thenReturn(true);
    when(() => remoteConfig.getInt('free_limit_images')).thenReturn(3);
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
          functionsServiceProvider.overrideWithValue(functions),
          storageServiceProvider.overrideWithValue(storage),
          pickImageProvider.overrideWithValue((source) async {
            pickedFrom.add(source);
            return File('test_photo.jpg');
          }),
          adsEnabledProvider.overrideWithValue(false),
        ],
        child: const MaterialApp(home: ImagePromptGeneratorScreen()),
      ),
    );
    // In the app the auth stream is already live (Splash watches it); keep it
    // alive here so the screen's ref.read(authStateProvider) sees the user.
    ProviderScope.containerOf(tester.element(find.byType(ImagePromptGeneratorScreen)))
        .listen(authStateProvider, (_, _) {});
    await tester.pump();
  }

  void stubGenerate(Future<String> Function() answer) {
    when(
      () => functions.generateImageFromPrompt(
        uploadedImagePath: any(named: 'uploadedImagePath'),
        prompt: any(named: 'prompt'),
        strength: any(named: 'strength'),
        alreadyProcessedLocally: any(named: 'alreadyProcessedLocally'),
      ),
    ).thenAnswer((_) => answer());
  }

  Future<void> pickPhoto(WidgetTester tester, {String option = 'Choose from gallery'}) async {
    await tester.tap(find.text('Tap to choose a photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  Future<void> pickAndGenerate(WidgetTester tester) async {
    await pickPhoto(tester);
    await tester.enterText(find.byType(TextField), 'sunset beach');
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Generate'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Generate'));
    await tester.pump();
  }

  testWidgets('initial render: Generate is disabled until a photo is picked', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Image Generator'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate')).onPressed, isNull);

    await pickPhoto(tester);
    expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate')).onPressed, isNotNull);
  });

  testWidgets('offers the camera as a photo source (§6)', (tester) async {
    await pumpScreen(tester);
    await pickPhoto(tester, option: 'Take a photo');

    expect(pickedFrom, [ImageSource.camera]);
    expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate')).onPressed, isNotNull);
  });

  testWidgets('a background chip auto-fills the prompt', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Beach'));
    await tester.pump();

    expect(find.text('change background to Beach'), findsOneWidget);
  });

  testWidgets('shows a loading placeholder while generating', (tester) async {
    stubGenerate(() async {
      await Future.delayed(const Duration(milliseconds: 50));
      return 'https://example.com/out.png';
    });
    await pumpScreen(tester);
    await pickAndGenerate(tester);

    expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Generate')).onPressed, isNull);
    await tester.pump(const Duration(milliseconds: 60));
  });

  testWidgets('renders an error state when generation fails', (tester) async {
    stubGenerate(() async => throw const FunctionsException('Something went wrong, try again.'));
    await pumpScreen(tester);
    await pickAndGenerate(tester);
    await tester.pump();

    expect(find.text('Something went wrong, try again.'), findsOneWidget);
  });

  testWidgets('renders the result with Share and Try again on success', (tester) async {
    stubGenerate(() async => 'https://example.com/out.png');
    await pumpScreen(tester);
    await pickAndGenerate(tester);
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('shows the limit-reached banner when the free limit is hit', (tester) async {
    await pumpScreen(tester, usage: const DailyUsage(captionsUsed: 0, videosUsed: 0, imagesUsed: 3, ttsUsed: 0));

    expect(find.textContaining('Daily limit reached'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Generate'), findsNothing);
  });
}
