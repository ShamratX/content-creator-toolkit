import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/usage_model.dart';
import 'auth_provider.dart';
import 'service_providers.dart';

final dailyUsageProvider = StreamProvider<DailyUsage>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(DailyUsage.empty);
  return ref.watch(firestoreServiceProvider).watchTodayUsage(user.uid);
});

/// True once the user has hit today's free limit for [tool] (display/UX
/// only — §3's server-side check in the Cloud Function is the real gate).
bool hasReachedLimit(DailyUsage usage, ToolKind tool, int limit, bool isPremium) {
  if (isPremium) return false;
  final used = switch (tool) {
    ToolKind.caption => usage.captionsUsed,
    ToolKind.video => usage.videosUsed,
    ToolKind.image => usage.imagesUsed,
    ToolKind.tts => usage.ttsUsed,
  };
  return used >= limit;
}
