import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/usage_provider.dart';
import '../../widgets/app_icon.dart';
import '../paywall/paywall_screen.dart';

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).value;
    final usage = ref.watch(dailyUsageProvider).value;
    final rc = ref.watch(remoteConfigReadyProvider);
    final isPremium = user?.isPremium ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: isPremium ? AppColors.coral.withValues(alpha: 0.08) : null,
              border: Border.all(color: isPremium ? AppColors.coral : Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                AppIcon('icon_crown', color: isPremium ? AppColors.coral : null),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(isPremium ? 'Premium plan' : 'Free plan', style: Theme.of(context).textTheme.titleLarge),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Today\'s usage', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          _UsageRow(
            label: 'Captions',
            used: usage?.captionsUsed ?? 0,
            limit: rc.freeLimitCaptions,
            isPremium: isPremium,
          ),
          _UsageRow(label: 'Video', used: usage?.videosUsed ?? 0, limit: rc.freeLimitVideos, isPremium: isPremium),
          _UsageRow(label: 'Image', used: usage?.imagesUsed ?? 0, limit: rc.freeLimitImages, isPremium: isPremium),
          _UsageRow(label: 'Audio', used: usage?.ttsUsed ?? 0, limit: rc.freeLimitTts, isPremium: isPremium),
          const SizedBox(height: AppSpacing.xxl),
          if (!isPremium)
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallScreen())),
              child: const Text('Upgrade to Premium'),
            )
          else
            OutlinedButton(
              onPressed: () => launchUrl(Uri.parse('https://play.google.com/store/account/subscriptions')),
              child: const Text('Manage subscription on Google Play'),
            ),
        ],
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  final String label;
  final int used;
  final int limit;
  final bool isPremium;

  const _UsageRow({required this.label, required this.used, required this.limit, required this.isPremium});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyLarge),
          Text(isPremium ? 'Unlimited' : '$used / $limit today', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
