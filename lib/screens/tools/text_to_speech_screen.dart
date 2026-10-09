import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_theme.dart';
import '../../config/tts_voices.dart';
import '../../models/usage_model.dart';
import '../../providers/ads_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/usage_provider.dart';
import '../../services/functions_exception.dart';
import '../../widgets/download_button.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/limit_reached_banner.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/shimmer_box.dart';
import '../paywall/paywall_screen.dart';

class TextToSpeechScreen extends ConsumerStatefulWidget {
  const TextToSpeechScreen({super.key});

  @override
  ConsumerState<TextToSpeechScreen> createState() => _TextToSpeechScreenState();
}

class _TextToSpeechScreenState extends ConsumerState<TextToSpeechScreen> {
  final _textController = TextEditingController();
  String _language = 'en-US';
  late String _voiceId = ttsVoicesByLanguage[_language]!.first.id;
  double _speed = 1.0;
  String _pitch = 'Normal';

  bool _isLoading = false;
  String? _error;
  String? _audioUrl;
  final _player = AudioPlayer();

  @override
  void dispose() {
    _textController.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final url = await ref
          .read(functionsServiceProvider)
          .generateSpeech(text: text, languageCode: _language, voiceId: _voiceId, speed: _speed, pitch: _pitch);
      setState(() => _audioUrl = url);
      recordGenerationForAds(ref);
      // Loading the player for in-app preview is best-effort and must never
      // block (or fail) the already-successful generation above — fire it
      // off without awaiting so the result renders immediately and the
      // user can download/share even if local playback setup is slow.
      unawaited(_player.setUrl(url).catchError((_) => null));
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
    final limit = ref.watch(remoteConfigReadyProvider).freeLimitTts;
    final limitReached = hasReachedLimit(usage, ToolKind.tts, limit, isPremium);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final voices = ttsVoicesByLanguage[_language]!.where((v) => isPremium || !v.premium).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Text to Speech')),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                TextField(
                  controller: _textController,
                  maxLines: 6,
                  maxLength: 5000,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Text to read aloud'),
                ),
                const SizedBox(height: AppSpacing.lg),
                DropdownButtonFormField<String>(
                  initialValue: _language,
                  decoration: const InputDecoration(labelText: 'Language'),
                  items: languageLabels.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _language = value;
                      _voiceId = ttsVoicesByLanguage[value]!.first.id;
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: voices.any((v) => v.id == _voiceId) ? _voiceId : voices.first.id,
                  decoration: const InputDecoration(labelText: 'Voice'),
                  items: voices
                      .map(
                        (v) => DropdownMenuItem(
                          value: v.id,
                          child: Text('${v.id}${v.premium ? ' (Premium)' : ''} · ${v.gender}'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _voiceId = value ?? _voiceId),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Speed: ${_speed.toStringAsFixed(1)}x', style: Theme.of(context).textTheme.labelLarge),
                Slider(
                  value: _speed,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  onChanged: (value) => setState(() => _speed = value),
                ),
                Text('Pitch', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: ['Low', 'Normal', 'High']
                      .map(
                        (p) => ChoiceChip(
                          label: Text(p),
                          selected: _pitch == p,
                          onSelected: (_) => setState(() => _pitch = p),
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
                    onPressed: (_isLoading || !isOnline || _textController.text.trim().isEmpty) ? null : _generate,
                    child: const Text('Generate Audio'),
                  ),
                const SizedBox(height: AppSpacing.xl),
                if (_isLoading) const ShimmerBox(height: 64, radius: AppRadius.lg),
                if (!_isLoading && _error != null) ErrorStateView(message: _error!, onRetry: _generate),
                if (!_isLoading && _error == null && _audioUrl != null)
                  _AudioPlayerCard(player: _player, url: _audioUrl!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioPlayerCard extends StatelessWidget {
  final AudioPlayer player;
  final String url;

  const _AudioPlayerCard({required this.player, required this.url});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            StreamBuilder<Duration>(
              stream: player.positionStream,
              builder: (context, snapshot) {
                final position = snapshot.data ?? Duration.zero;
                final total = player.duration ?? Duration.zero;
                return Column(
                  children: [
                    Slider(
                      value: position.inMilliseconds.clamp(0, total.inMilliseconds + 1).toDouble(),
                      max: (total.inMilliseconds + 1).toDouble(),
                      onChanged: (value) => player.seek(Duration(milliseconds: value.toInt())),
                    ),
                    StreamBuilder<PlayerState>(
                      stream: player.playerStateStream,
                      builder: (context, stateSnapshot) {
                        final playing = stateSnapshot.data?.playing ?? false;
                        return IconButton(
                          iconSize: 40,
                          icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_filled),
                          onPressed: () => playing ? player.pause() : player.play(),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => Share.shareUri(Uri.parse(url)),
                  icon: const Icon(Icons.share, size: 18),
                  label: const Text('Share'),
                ),
                DownloadButton(url: url, fileName: 'speech_${DateTime.now().millisecondsSinceEpoch}.mp3'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
