import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/remote_config_provider.dart';
import 'services/remote_config_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // §16: Cloud Functions enforce App Check, so every callable needs a token.
  // Debug builds use the debug provider — register the debug token printed
  // in logcat/Xcode under Firebase Console → App Check → Manage debug tokens.
  await FirebaseAppCheck.instance.activate(
    androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
    appleProvider: kDebugMode ? AppleProvider.debug : AppleProvider.appAttestWithDeviceCheckFallback,
  );

  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  final remoteConfigService = RemoteConfigService(
    forceApisDisabled: kDebugMode && dotenv.env['FORCE_APIS_DISABLED'] == 'true',
  );
  await remoteConfigService.initialize();

  runApp(
    ProviderScope(
      overrides: [remoteConfigReadyProvider.overrideWithValue(remoteConfigService)],
      child: const ContentCreatorToolkitApp(),
    ),
  );
}
