import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/ads_config.dart';

/// Free-tier ads (§9). The SDK is only initialized the first time an ad is
/// actually requested, so nothing ad-related runs while ads are suppressed
/// (premium_enabled=false, or a Premium user — see `adsEnabledProvider`).
class AdsService {
  bool _initialized = false;
  int _generations = 0;

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    await MobileAds.instance.initialize();
  }

  /// Counts a successful generation and shows an interstitial on every
  /// [AdsConfig.interstitialEvery]th one. Ad failures are swallowed — an ad
  /// must never block or break the tool the user just used.
  Future<void> onGenerationCompleted() async {
    _generations++;
    if (_generations % AdsConfig.interstitialEvery != 0) return;
    final unitId = AdsConfig.interstitialUnitId;
    if (unitId.isEmpty) return;

    await ensureInitialized();
    await InterstitialAd.load(
      adUnitId: unitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) => ad.dispose(),
            onAdFailedToShowFullScreenContent: (ad, _) => ad.dispose(),
          );
          ad.show();
        },
        onAdFailedToLoad: (_) {},
      ),
    );
  }
}
