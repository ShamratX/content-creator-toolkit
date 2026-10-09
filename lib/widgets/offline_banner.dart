import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_theme.dart';
import '../providers/connectivity_provider.dart';

/// §11: a persistent banner when there's no internet, instead of letting
/// a Generate call fail silently.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    if (isOnline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: AppColors.error,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
      child: const Text(
        'No internet connection — generating is paused until you\'re back online.',
        style: TextStyle(color: Colors.white, fontSize: AppTypeScale.caption, fontWeight: FontWeight.w500),
        textAlign: TextAlign.center,
      ),
    );
  }
}
