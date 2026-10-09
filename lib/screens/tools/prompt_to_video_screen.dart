import 'dart:async';
import 'dart:io';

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
import '../../widgets/download_button.dart';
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

  /// §5 "Upload my own": the picked file, uploaded to audio_uploads/ on Generate.
  File? _customMusic;
  int _musicFieldVersion = 0; // bumped to reset the dropdown when a pick is cancelled

  static const _durations = [10, 15, 30];
  static const _styles = ['Cinematic', 'Casual', 'Animated', 'Professional'];
  static const _uploadOwn = 'Upload my own';
  static const _musicOptions = ['Upbeat', 'Calm', 'Dramatic', 'None', _uploadOwn];
  static const _maxMusicBytes = 20 * 1024 * 1024; // storage.rules cap

  Future<void> _onMusicChanged(String? value) async {
    if (value == null) return;
    if (value != _uploadOwn) {
      setState(() => _musicChoice = value);
      return;
    }
    await _pickMusic();
  }

  Future<void> _pickMusic() async {
    final file = await ref.read(pickAudioProvider)();
    if (!mounted) return;
    if (file == null) {
      // Cancelled: snap the dropdown back to the previous choice.
      setState(() => _musicFieldVersion++);
      return;
    }
    if (await file.length() >= _maxMusicBytes) {
      setState(() {
        _musicFieldVersion++;
        _error = 'Music files must be under 20 MB.';
      });
      return;
    }
    setState(() {
      _musicChoice = _uploadOwn;
      _customMusic = file;
      _error = null;
    });
  }

  Future<String> _uploadMusic(File file) {
    final uid = ref.read(authStateProvider).value!.uid;
    final dot = file.path.lastIndexOf('.');
    final ext = dot == -1 ? '.mp3' : file.path.substring(dot);
    final completer = Completer<String>();
    ref
        .read(storageServiceProvider)
        .uploadAudio(
          uid: uid,
          file: file,
          fileName: 'music_${DateTime.now().millisecondsSinceEpoch}$ext',
          onComplete: (path) {
            if (!completer.isCompleted) completer.complete(path);
          },
          onError: (error) {
            if (!completer.isCompleted) completer.completeError(error);
          },
        )
        .listen((_) {});
    return completer.future;
  }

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
      final customMusic = _musicChoice == _uploadOwn ? _customMusic : null;
      final customMusicPath = customMusic == null ? null : await _uploadMusic(customMusic);
      final jobId = await ref
          .read(functionsServiceProvider)
          .startVideoJob(
            prompt: prompt,
            duration: _duration,
            style: _style,
            musicChoice: _musicChoice,
            customMusicPath: customMusicPath,
          );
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
                key: ValueKey(_musicFieldVersion),
                initialValue: _musicChoice,
                decoration: const InputDecoration(labelText: 'Music'),
                items: _musicOptions.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: _onMusicChanged,
              ),
              if (_musicChoice == _uploadOwn && _customMusic != null)
                Row(
                  children: [
                    const Icon(Icons.music_note, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _customMusic!.uri.pathSegments.last,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton(onPressed: _pickMusic, child: const Text('Change')),
                  ],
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
              if (_jobId != null) _JobProgress(key: ValueKey(_jobId), jobId: _jobId!, onRetry: _start),
            ],
          ),
        ),
      ],
    );
  }
}

class _JobProgress extends ConsumerStatefulWidget {
  final String jobId;
  final VoidCallback onRetry;

  const _JobProgress({super.key, required this.jobId, required this.onRetry});

  @override
  ConsumerState<_JobProgress> createState() => _JobProgressState();
}

class _JobProgressState extends ConsumerState<_JobProgress> {
  // Subscribed once per job (keyed by jobId), not on every parent rebuild.
  late final Stream<Map<String, dynamic>> _job = ref.read(firestoreServiceProvider).watchVideoJob(widget.jobId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: _job,
      builder: (context, snapshot) {
        final data = snapshot.data ?? {};
        final status = data['status'] as String? ?? 'queued';

        if (status == 'failed') {
          return ErrorStateView(
            message: data['error'] as String? ?? 'Video generation failed.',
            onRetry: widget.onRetry,
          );
        }
        if (status == 'done' && data['outputUrl'] != null) {
          return _VideoResult(jobId: widget.jobId, url: data['outputUrl'] as String, onRegenerate: widget.onRetry);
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
  final String jobId;
  final String url;
  final VoidCallback onRegenerate;

  const _VideoResult({required this.jobId, required this.url, required this.onRegenerate});

  @override
  State<_VideoResult> createState() => _VideoResultState();
}

class _VideoResultState extends State<_VideoResult> {
  late String _url = widget.url;
  late VideoPlayerController _controller = _open(_url);

  VideoPlayerController _open(String url) => VideoPlayerController.networkUrl(Uri.parse(url))
    ..initialize().then((_) {
      if (mounted) setState(() {});
    });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// §5 Trim: pick a range, the server cuts it, and the result switches to
  /// the trimmed copy so Share/Download apply to it.
  Future<void> _trim() async {
    _controller.pause();
    final trimmedUrl = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TrimSheet(jobId: widget.jobId, controller: _controller),
    );
    if (trimmedUrl == null || !mounted) return;
    final old = _controller;
    setState(() {
      _url = trimmedUrl;
      _controller = _open(trimmedUrl);
    });
    old.dispose();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Trimmed copy saved to your Library')));
  }

  @override
  Widget build(BuildContext context) {
    final ready = _controller.value.isInitialized;
    return Column(
      children: [
        if (ready)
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
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: () => Share.shareUri(Uri.parse(_url)),
              icon: const AppIcon('icon_share', size: 18),
              label: const Text('Share'),
            ),
            DownloadButton(url: _url, fileName: 'video_${DateTime.now().millisecondsSinceEpoch}.mp4'),
            TextButton.icon(
              onPressed: ready ? _trim : null,
              icon: const Icon(Icons.content_cut, size: 18),
              label: const Text('Trim'),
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

String _formatSeconds(double seconds) {
  final whole = seconds.round();
  return '${whole ~/ 60}:${(whole % 60).toString().padLeft(2, '0')}';
}

class _TrimSheet extends ConsumerStatefulWidget {
  final String jobId;
  final VideoPlayerController controller;

  const _TrimSheet({required this.jobId, required this.controller});

  @override
  ConsumerState<_TrimSheet> createState() => _TrimSheetState();
}

class _TrimSheetState extends ConsumerState<_TrimSheet> {
  static const _minClipSeconds = 1.0; // matches trimVideo's server-side minimum

  late final double _total = widget.controller.value.duration.inMilliseconds / 1000;
  late RangeValues _range = RangeValues(0, _total);
  bool _saving = false;
  String? _error;

  bool get _validRange => _range.end - _range.start >= _minClipSeconds;

  void _onChanged(RangeValues values) {
    final moved = values.start != _range.start ? values.start : values.end;
    widget.controller.seekTo(Duration(milliseconds: (moved * 1000).round()));
    setState(() => _range = values);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final url = await ref
          .read(functionsServiceProvider)
          .trimVideo(jobId: widget.jobId, startSeconds: _range.start, endSeconds: _range.end);
      if (mounted) Navigator.of(context).pop(url);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is FunctionsException ? e.message : 'Couldn\'t trim the video — try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Trim video', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            AspectRatio(aspectRatio: widget.controller.value.aspectRatio, child: VideoPlayer(widget.controller)),
            const SizedBox(height: AppSpacing.md),
            RangeSlider(
              values: _range,
              max: _total,
              labels: RangeLabels(_formatSeconds(_range.start), _formatSeconds(_range.end)),
              onChanged: _saving ? null : _onChanged,
            ),
            Text(
              '${_formatSeconds(_range.start)} – ${_formatSeconds(_range.end)}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              onPressed: (_saving || !_validRange) ? null : _save,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save trimmed copy'),
            ),
          ],
        ),
      ),
    );
  }
}
