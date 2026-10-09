// §15 Layer 5: the first-run flow from §8 end to end against the Firebase
// emulator suite — splash → guest login → generate a caption → hit the
// daily limit → see the paywall.
//
// Run with an Android emulator booted:
//   firebase emulators:exec --project=content-creator-toolkit-dev \
//     "flutter test integration_test"
// (10.0.2.2 is the host machine as seen from the Android emulator; pass
// --dart-define=EMULATOR_HOST=<ip> for a physical device.)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:content_creator_toolkit/app.dart';
import 'package:content_creator_toolkit/providers/remote_config_provider.dart';
import 'package:content_creator_toolkit/services/remote_config_service.dart';

const _host = String.fromEnvironment('EMULATOR_HOST', defaultValue: '10.0.2.2');

// The emulators accept any well-formed options; only projectId must match
// the one `firebase emulators:exec --project` runs under.
const _emulatorOptions = FirebaseOptions(
  apiKey: 'emulator-api-key',
  appId: '1:1234567890:android:0000000000000000',
  messagingSenderId: '1234567890',
  projectId: 'content-creator-toolkit-dev',
  storageBucket: 'content-creator-toolkit-dev.appspot.com',
);

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  // Say what *is* on screen, so a CI failure explains itself.
  final visible = find
      .byType(Text)
      .evaluate()
      .map((e) => (e.widget as Text).data)
      .whereType<String>()
      .where((t) => t.trim().isNotEmpty)
      .toSet();
  throw TestFailure('Timed out waiting for $finder.\nVisible text: ${visible.join(' | ')}');
}

/// Scrolls [finder] into view before tapping. The CI emulator's screen is
/// small, and a tap on a widget that's built but below the fold silently
/// misses — that's what kept Generate from ever firing.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(options: _emulatorOptions);
    await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_host, 8080);
    FirebaseFunctions.instance.useFunctionsEmulator(_host, 5001);
    await FirebaseStorage.instance.useStorageEmulator(_host, 9199);
    await FirebaseAuth.instance.signOut();
  });

  testWidgets('splash → guest → caption → daily limit → paywall', (tester) async {
    // Remote Config has no emulator: initialize() falls back to the safe
    // defaults (apis_enabled=false, free_limit_captions=5), exactly the
    // Phase 1 configuration this flow must work under.
    final remoteConfig = RemoteConfigService();
    await remoteConfig.initialize();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [remoteConfigReadyProvider.overrideWithValue(remoteConfig)],
        child: const ContentCreatorToolkitApp(),
      ),
    );

    // Splash routes a signed-out user to Login.
    await _pumpUntilFound(tester, find.text('Continue as Guest'));
    await _tapVisible(tester, find.text('Continue as Guest'));

    // Home shell opens on the Captions tab.
    await _pumpUntilFound(tester, find.text('Caption Generator'));
    await tester.enterText(find.byType(TextField).first, 'morning coffee');
    FocusManager.instance.primaryFocus?.unfocus(); // close the keyboard
    await tester.pump(const Duration(milliseconds: 500));

    // Free limit is 5/day: each Generate goes through the generateCaptions
    // function (local templates, zero API cost) and bumps the server counter.
    final enabledGenerate = find.byWidgetPredicate(
      (w) => w is ElevatedButton && w.onPressed != null && w.child is Text && (w.child! as Text).data == 'Generate',
    );
    for (var i = 0; i < 5; i++) {
      await _pumpUntilFound(tester, enabledGenerate);
      await _tapVisible(tester, enabledGenerate);
      await _pumpUntilFound(tester, find.widgetWithText(OutlinedButton, 'Regenerate'));
    }

    // The 5th use exhausts the limit: Generate is replaced by the banner.
    await _pumpUntilFound(tester, find.textContaining('Daily limit reached'));
    expect(find.widgetWithText(ElevatedButton, 'Generate'), findsNothing);

    await _tapVisible(tester, find.widgetWithText(TextButton, 'Upgrade'));
    await _pumpUntilFound(tester, find.text('Unlock everything'));
    // Guests must create an account before purchasing (§11).
    expect(find.text('Create an account to upgrade'), findsOneWidget);
  });
}
