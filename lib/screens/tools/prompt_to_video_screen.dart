import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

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
import '../paywall/paywall_screen.dart';

class PromptToVideoScreen extends ConsumerWidget {
  const PromptToVideoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rc = ref.watch(remoteConfigReadyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Video Generator')),
      body: rc.apisEnabled ? const _VideoGeneratorBody() : const _ComingSoonBody(),
    );
  }
}

/// §5, §12: Phase 1 ships this tool locked — a real generative-video call
/// can't run at zero cost, so it stays off until apis_enabled is flipped.
class _ComingSoonBody extends StatefulWidget {
  const _ComingSoonBody();

  @override
  State<_ComingSoonBody> createState() => _ComingSoonBodyState();
}

class _ComingSoonBodyState extends State<_ComingSoonBody> {
  bool _notified = false;

  Future<void> _notifyMe() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('video_tool_notify_me', true);
    setState(() => _notified = true);
  }

  @override
  Widget build(BuildContext context) {
    return EmptyStateView(
      title: 'Video generator — coming soon',
      message: 'We\'re bringing prompt-to-video to life. Tap below and we\'ll let you know the moment it\'s ready.',
      action: _notified
          ? const Text(
              'We\'ll let you know!',
              style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600),
            )
          : ElevatedButton(onPressed: _notifyMe, child: const Text('Notify me')),
    );
  }
}

class _VideoGeneratorBody extends ConsumerStatefulWidget {
  const _VideoGeneratorBody();

  @override
  ConsumerState<_VideoGeneratorBody> createState() => _VideoGeneratorBodyState();
}

class _VideoGeneratorBodyState extends ConsumerState<_VideoGeneratorBody> {
  final _promptController = TextEditingController();
  int _duration = 15;
  String _style = 'Cinematic';
  String _musicChoice = 'Upbeat';

  bool _isSubmitting = false;
  String? _error;
  String? _jobId;

  static const _durations = [10, 15, 30];
  static const _styles = ['Cinematic', 'Casual', 'Animated', 'Professional'];
  static const _musicOptions = ['Upbeat', 'Calm', 'Dramatic', 'None'];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final prompt = _promptController.text.trim();
    if (prompt.isEmpty) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final jobId = await ref
          .read(functionsServiceProvider)
          .startVideoJob(prompt: prompt, duration: _duration, style: _style, musicChoice: _musicChoice);
      setState(() => _jobId = jobId);
      recordGenerationForAds(ref);
    } catch (e) {
      setState(() => _error = e is FunctionsException ? e.message : 'Something went wrong, try again.');
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usage = ref.watch(dailyUsageProvider).value ?? DailyUsage.empty;
    final isPremium = ref.watch(isPremiumProvider);
    final limit = ref.watch(remoteConfigReadyProvider).freeLimitVideos;
    final limitReached = hasReachedLimit(usage, ToolKind.video, limit, isPremium);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;

    return Column(
      children: [
        const OfflineBanner(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              TextField(
                controller: _promptController,
                maxLines: 4,
                maxLength: 500,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Describe the scene'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Duration', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: _durations
                    .map(
                      (d) => ChoiceChip(
                        label: Text('${d}s'),
                        selected: _duration == d,
                        onSelected: (_) => setState(() => _duration = d),
                      ),
                    )
                    .toList(),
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
              DropdownButtonFormField<String>(
                initialValue: _musicChoice,
                decoration: const InputDecoration(labelText: 'Music'),
                items: _musicOptions.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (value) => setState(() => _musicChoice = value ?? _musicChoice),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (limitReached)
                LimitReachedBanner(
                  onUpgradePressed: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallScreen())),
                )
              else
                ElevatedButton(
                  onPressed: (_isSubmitting || !isOnline || _promptController.text.trim().isEmpty) ? null : _start,
                  child: const Text('Generate Video'),
                ),
              const SizedBox(height: AppSpacing.xl),
              if (_error != null) ErrorStateView(message: _error!, onRetry: _start),
              if (_jobId != null) _JobProgress(jobId: _jobId!, onRetry: _start),
            ],
          ),
        ),
      ],
    );
  }
}

class _JobProgress extends ConsumerWidget {
  final String jobId;
  final VoidCallback onRetry;

  const _JobProgress({required this.jobId, required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: ref.read(firestoreServiceProvider).watchVideoJob(jobId),
      builder: (context, snapshot) {
        final data = snapshot.data ?? {};
        final status = data['status'] as String? ?? 'queued';

        if (status == 'failed') {
          return ErrorStateView(message: data['error'] as String? ?? 'Video generation failed.', onRetry: onRetry);
        }
        if (status == 'done' && data['outputUrl'] != null) {
          return _VideoResult(url: data['outputUrl'] as String, onRegenerate: onRetry);
        }

        final label = switch (status) {
          'generating' => 'Generating your video…',
          'muxing_audio' => 'Adding your music…',
          _ => 'Queued…',
        };
        return Column(
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.sm),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        );
      },
    );
  }
}

class _VideoResult extends StatefulWidget {
  final String url;
  final VoidCallback onRegenerate;

  const _VideoResult({required this.url, required this.onRegenerate});

  @override
  State<_VideoResult> createState() => _VideoResultState();
}

class _VideoResultState extends State<_VideoResult> {
  late final VideoPlayerController _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
    ..initialize().then((_) => setState(() {}));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_controller.value.isInitialized)
          AspectRatio(
            aspectRatio: _controller.value.aspectRatio,
            child: Stack(
              alignment: Alignment.center,
              children: [
                VideoPlayer(_controller),
                IconButton(
                  iconSize: 56,
                  color: Colors.white,
                  icon: Icon(_controller.value.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled),
                  onPressed: () => setState(() {
                    _controller.value.isPlaying ? _controller.pause() : _controller.play();
                  }),
                ),
              ],
            ),
          )
        else
          const AspectRatio(
            aspectRatio: 16 / 9,
            child: Center(child: CircularProgressIndicator()),
          ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: () => Share.shareUri(Uri.parse(widget.url)),
              icon: const AppIcon('icon_share', size: 18),
              label: const Text('Share'),
            ),
            TextButton.icon(
              onPressed: widget.onRegenerate,
              icon: const AppIcon('icon_regenerate', size: 18),
              label: const Text('Regenerate'),
            ),
          ],
        ),
      ],
    );
  }
}
