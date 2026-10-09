import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_theme.dart';
import '../../models/usage_model.dart';
import '../../providers/ads_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/usage_provider.dart';
import '../../services/functions_exception.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/limit_reached_banner.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/shimmer_box.dart';
import '../paywall/paywall_screen.dart';

const _styles = ['Funny', 'Professional', 'Viral', 'Casual', 'Emotional'];
const _platforms = ['Instagram', 'TikTok', 'LinkedIn', 'Facebook', 'X'];

class CaptionGeneratorScreen extends ConsumerStatefulWidget {
  const CaptionGeneratorScreen({super.key});

  @override
  ConsumerState<CaptionGeneratorScreen> createState() => _CaptionGeneratorScreenState();
}

class _CaptionGeneratorScreenState extends ConsumerState<CaptionGeneratorScreen> {
  final _topicController = TextEditingController();
  String _style = _styles.first;
  String _platform = _platforms.first;

  bool _isLoading = false;
  String? _error;
  List<Map<String, dynamic>>? _captions;

  @override
  void dispose() {
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final topic = _topicController.text.trim();
    if (topic.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await ref
          .read(functionsServiceProvider)
          .generateCaptions(topic: topic, style: _style, platform: _platform);
      setState(() => _captions = result);
      recordGenerationForAds(ref);
    } catch (e) {
      setState(() => _error = e is FunctionsException ? e.message : 'Something went wrong, try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usage = ref.watch(dailyUsageProvider).value ?? DailyUsage.empty;
    final isPremium = ref.watch(isPremiumProvider);
    final limit = ref.watch(remoteConfigReadyProvider).freeLimitCaptions;
    final limitReached = hasReachedLimit(usage, ToolKind.caption, limit, isPremium);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;

    return Scaffold(
      appBar: AppBar(title: const Text('Caption Generator')),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                TextField(
                  controller: _topicController,
                  maxLength: 200,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'What\'s the post about?',
                    hintText: 'e.g. launching our new matcha latte',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Style', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: _styles
                      .map(
                        (s) => ChoiceChip(
                          label: Text(s),
                          selected: _style == s,
                          onSelected: (_) => setState(() => _style = s),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Platform', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: _platforms
                      .map(
                        (p) => ChoiceChip(
                          label: Text(p),
                          selected: _platform == p,
                          onSelected: (_) => setState(() => _platform = p),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.xl),
                if (limitReached)
                  LimitReachedBanner(
                    onUpgradePressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallScreen())),
                  )
                else
                  ElevatedButton(
                    onPressed: (_isLoading || !isOnline || _topicController.text.trim().isEmpty) ? null : _generate,
                    child: const Text('Generate'),
                  ),
                const SizedBox(height: AppSpacing.xl),
                if (_isLoading) const _CaptionListSkeleton(),
                if (!_isLoading && _error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                    child: ErrorStateView(message: _error!, onRetry: _generate),
                  ),
                if (!_isLoading && _error == null && _captions != null)
                  _CaptionResults(captions: _captions!, onRegenerate: _generate),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CaptionListSkeleton extends StatelessWidget {
  const _CaptionListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        3,
        (i) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ShimmerBox(height: 16),
              const SizedBox(height: AppSpacing.xs),
              ShimmerBox(width: 220, height: 16),
              const SizedBox(height: AppSpacing.sm),
              const ShimmerBox(width: 140, height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptionResults extends StatelessWidget {
  final List<Map<String, dynamic>> captions;
  final VoidCallback onRegenerate;

  const _CaptionResults({required this.captions, required this.onRegenerate});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final caption in captions) _CaptionCard(caption: caption),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: onRegenerate,
          icon: const AppIcon('icon_regenerate', size: 18),
          label: const Text('Regenerate'),
        ),
      ],
    );
  }
}

class _CaptionCard extends StatelessWidget {
  final Map<String, dynamic> caption;

  const _CaptionCard({required this.caption});

  @override
  Widget build(BuildContext context) {
    final text = caption['text'] as String? ?? '';
    final hashtags = (caption['hashtags'] as List?)?.cast<String>() ?? const [];

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: Theme.of(context).textTheme.bodyLarge),
            if (hashtags.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                children: hashtags
                    .map(
                      (h) => Text(
                        h,
                        style: const TextStyle(color: AppColors.teal, fontSize: AppTypeScale.caption),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const AppIcon('icon_copy', size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '$text ${hashtags.join(' ')}'.trim()));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
                  },
                ),
                IconButton(
                  icon: const AppIcon('icon_share', size: 18),
                  onPressed: () => Share.share('$text ${hashtags.join(' ')}'.trim()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
