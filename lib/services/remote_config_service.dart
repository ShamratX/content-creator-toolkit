import 'package:firebase_remote_config/firebase_remote_config.dart';

/// Thin wrapper over Remote Config (§3, §12). Defaults match the spec's
/// safe-by-default values: apis_enabled=false, premium_enabled=false, so a
/// fresh install never calls a paid API before anyone configures anything.
class RemoteConfigService {
  RemoteConfigService({FirebaseRemoteConfig? remoteConfig, this.forceApisDisabled = false})
    : _rc = remoteConfig ?? FirebaseRemoteConfig.instance;

  final FirebaseRemoteConfig _rc;

  /// Local dev override (FORCE_APIS_DISABLED in .env, debug builds only).
  final bool forceApisDisabled;

  Future<void> initialize() async {
    await _rc.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(minutes: 15),
      ),
    );
    await _rc.setDefaults(const {
      'apis_enabled': false,
      'premium_enabled': false,
      'free_limit_captions': 5,
      'free_limit_videos': 1,
      'free_limit_images': 3,
      'free_limit_tts': 5,
    });
    try {
      await _rc.fetchAndActivate();
    } catch (_) {
      // Network failure: fall back to the safe defaults set above.
    }
  }

  bool get apisEnabled => !forceApisDisabled && _rc.getBool('apis_enabled');
  bool get premiumEnabled => _rc.getBool('premium_enabled');
  int get freeLimitCaptions => _rc.getInt('free_limit_captions');
  int get freeLimitVideos => _rc.getInt('free_limit_videos');
  int get freeLimitImages => _rc.getInt('free_limit_images');
  int get freeLimitTts => _rc.getInt('free_limit_tts');
}
