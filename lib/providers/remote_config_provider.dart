import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/remote_config_service.dart';
import 'service_providers.dart';

/// Initialized once in main.dart (fetchAndActivate completed) and exposed
/// so screens can read apis_enabled/premium_enabled/free_limit_* (§3, §12).
final remoteConfigReadyProvider = Provider<RemoteConfigService>((ref) {
  return ref.watch(remoteConfigServiceProvider);
});
