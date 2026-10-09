// PLACEHOLDER — regenerate this file for real before running against a
// live Firebase project: from the repo root, run
//   firebase login
//   flutterfire configure
// which overwrites this file with your actual project's values and
// registers the Android/iOS apps (§10, §12, README "Setup").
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
