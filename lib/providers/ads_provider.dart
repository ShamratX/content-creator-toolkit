import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ads_service.dart';
import 'auth_provider.dart';
import 'remote_config_provider.dart';

final adsServiceProvider = Provider<AdsService>((ref) => AdsService());

/// §9, §12: ads only for free-tier users, and only once monetization is on
/// (premium_enabled=true) — no ads before the Premium gate exists.
final adsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(remoteConfigReadyProvider).premiumEnabled && !ref.watch(isPremiumProvider);
});

/// Call after a successful generation on any tool screen.
void recordGenerationForAds(WidgetRef ref) {
  if (ref.read(adsEnabledProvider)) ref.read(adsServiceProvider).onGenerationCompleted();
}
