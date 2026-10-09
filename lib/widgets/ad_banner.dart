import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/ads_config.dart';
import '../providers/ads_provider.dart';

/// §9: AdMob banner for the tool screens. Renders nothing (and loads
/// nothing) unless `adsEnabledProvider` is true.
class AdBanner extends ConsumerWidget {
  const AdBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(adsEnabledProvider) || AdsConfig.bannerUnitId.isEmpty) return const SizedBox.shrink();
    return const _LoadedBanner();
  }
}

class _LoadedBanner extends ConsumerStatefulWidget {
  const _LoadedBanner();

  @override
  ConsumerState<_LoadedBanner> createState() => _LoadedBannerState();
}

class _LoadedBannerState extends ConsumerState<_LoadedBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ref.read(adsServiceProvider).ensureInitialized();
    if (!mounted) return;
    final ad = BannerAd(
      size: AdSize.banner,
      adUnitId: AdsConfig.bannerUnitId,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    );
    _ad = ad;
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
