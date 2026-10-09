// PLACEHOLDER copy of lib/firebase_options.dart, which is local-only
// (gitignored, like google-services.json; see SECRETS.md). Generate the real
// file from the repo root with:
//   firebase login
//   flutterfire configure
// CI and fresh clones without a Firebase project copy this file instead:
//   cp lib/firebase_options.example.dart lib/firebase_options.dart
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const web = FirebaseOptions(
    apiKey: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    appId: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    messagingSenderId: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    projectId: 'content-creator-toolkit-dev',
  );

  static const android = FirebaseOptions(
    apiKey: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    appId: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    messagingSenderId: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    projectId: 'content-creator-toolkit-dev',
  );

  static const ios = FirebaseOptions(
    apiKey: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    appId: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    messagingSenderId: 'REPLACE_VIA_FLUTTERFIRE_CONFIGURE',
    projectId: 'content-creator-toolkit-dev',
    iosBundleId: 'com.contentcreatortoolkit.contentCreatorToolkit',
  );
}
