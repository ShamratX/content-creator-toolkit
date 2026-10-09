import 'dart:io';

import 'package:flutter/foundation.dart';

/// AdMob ad unit ids (§9). Debug/profile builds use Google's public test
/// units; release builds read the real ones from --dart-define:
///   flutter build appbundle --release \
///     --dart-define=ADMOB_BANNER_ID=ca-app-pub-xxx/yyy \
///     --dart-define=ADMOB_INTERSTITIAL_ID=ca-app-pub-xxx/zzz
/// The AdMob *app* id lives in AndroidManifest.xml / Info.plist.
class AdsConfig {
  static String get bannerUnitId {
    if (kReleaseMode) return const String.fromEnvironment('ADMOB_BANNER_ID');
    return Platform.isIOS ? 'ca-app-pub-3940256099942544/2934735716' : 'ca-app-pub-3940256099942544/6300978111';
  }

  static String get interstitialUnitId {
    if (kReleaseMode) return const String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
    return Platform.isIOS ? 'ca-app-pub-3940256099942544/4411468910' : 'ca-app-pub-3940256099942544/1033173712';
  }

  /// §9: an interstitial every Nth successful generation.
  static const interstitialEvery = 3;
}
