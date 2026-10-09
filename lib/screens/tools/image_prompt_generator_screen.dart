import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_theme.dart';
import '../../models/usage_model.dart';
import '../../providers/ads_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/usage_provider.dart';
import '../../services/background_removal_service.dart';
import '../../services/functions_exception.dart';
import '../../widgets/download_button.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/limit_reached_banner.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/shimmer_box.dart';
import '../paywall/paywall_screen.dart';

const _backgroundChips = ['Beach', 'City', 'Forest', 'Indoor', 'Custom Color', 'Gradient', 'Blur'];
const _strengths = ['Light', 'Medium', 'Strong'];

class ImagePromptGeneratorScreen extends ConsumerStatefulWidget {
  const ImagePromptGeneratorScreen({super.key});

  @override
  ConsumerState<ImagePromptGeneratorScreen> createState() => _ImagePromptGeneratorScreenState();
}

class _ImagePromptGeneratorScreenState extends ConsumerState<ImagePromptGeneratorScreen> {
  final _promptController = TextEditingController();

  File? _pickedImage;
  String? _selectedChip;
  String _strength = 'Medium';

  bool _isLoading = false;
  String? _error;
  String? _resultUrl;

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  /// §6: gallery or camera.
  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final file = await ref.read(pickImageProvider)(source);
    if (file == null || !mounted) return;
    setState(() {
      _pickedImage = file;
      _resultUrl = null;
      _error = null;
    });
  }

  void _selectChip(String chip) {
    setState(() {
      _selectedChip = chip;
      if (chip != 'Blur' && chip != 'Custom Color' && chip != 'Gradient') {
        _promptController.text = 'change background to $chip';
      }
    });
  }

  Future<void> _generate() async {
    final image = _pickedImage;
    if (image == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final rc = ref.read(remoteConfigReadyProvider);
      final uid = ref.read(authStateProvider).value!.uid;
      final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';

      if (!rc.apisEnabled) {
        // Phase 1 (§6): remove background on-device, composite blur/solid
        // locally — never calls a paid API while apis_enabled=false.
        final style = _selectedChip == 'Blur' ? BackgroundStyle.blur : BackgroundStyle.solidColor;
        final processedBytes = await ref.read(backgroundRemovalServiceProvider).process(imageFile: image, style: style);
        final tempFile = await File('${image.path}_processed.jpg').writeAsBytes(processedBytes);

        final storagePath = await _uploadAndAwait(uid, tempFile, fileName);
        final url = await ref
            .read(functionsServiceProvider)
            .generateImageFromPrompt(
              uploadedImagePath: storagePath,
              prompt: _promptController.text.trim().isEmpty ? 'background replace' : _promptController.text.trim(),
              strength: _strength,
              alreadyProcessedLocally: true,
            );
        setState(() => _resultUrl = url);
        recordGenerationForAds(ref);
      } else {
        final storagePath = await _uploadAndAwait(uid, image, fileName);
        final url = await ref
            .read(functionsServiceProvider)
            .generateImageFromPrompt(
              uploadedImagePath: storagePath,
              prompt: _promptController.text.trim(),
              strength: _strength,
              alreadyProcessedLocally: false,
            );
        setState(() => _resultUrl = url);
        recordGenerationForAds(ref);
      }
    } catch (e) {
      setState(() => _error = e is FunctionsException ? e.message : 'Something went wrong, try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<String> _uploadAndAwait(String uid, File file, String fileName) {
    final completer = Completer<String>();
    ref
        .read(storageServiceProvider)
        .uploadImage(
          uid: uid,
          file: file,
          fileName: fileName,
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
  Widget build(BuildContext context) {
    final usage = ref.watch(dailyUsageProvider).value ?? DailyUsage.empty;
    final isPremium = ref.watch(isPremiumProvider);
    final limit = ref.watch(remoteConfigReadyProvider).freeLimitImages;
    final limitReached = hasReachedLimit(usage, ToolKind.image, limit, isPremium);
    final isOnline = ref.watch(isOnlineProvider).value ?? true;

    return Scaffold(
      appBar: AppBar(title: const Text('Image Generator')),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                GestureDetector(
                  onTap: _pickImage,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Theme.of(context).dividerColor),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        image: _pickedImage != null
                            ? DecorationImage(image: FileImage(_pickedImage!), fit: BoxFit.cover, onError: (_, _) {})
                            : null,
                      ),
                      child: _pickedImage == null ? const Center(child: Text('Tap to choose a photo')) : null,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: _promptController,
                  maxLength: 300,
                  decoration: const InputDecoration(labelText: 'Describe the result you want'),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Background', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: _backgroundChips
                      .map(
                        (c) =>
                            ChoiceChip(label: Text(c), selected: _selectedChip == c, onSelected: (_) => _selectChip(c)),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Strength', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: _strengths
                      .map(
                        (s) => ChoiceChip(
                          label: Text(s),
                          selected: _strength == s,
                          onSelected: (_) => setState(() => _strength = s),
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
                    onPressed: (_isLoading || !isOnline || _pickedImage == null) ? null : _generate,
                    child: const Text('Generate'),
                  ),
                const SizedBox(height: AppSpacing.xl),
                if (_isLoading) const ShimmerBox(height: 220, radius: AppRadius.lg),
                if (!_isLoading && _error != null) ErrorStateView(message: _error!, onRetry: _generate),
                if (!_isLoading && _error == null && _resultUrl != null)
                  _ResultView(url: _resultUrl!, onRegenerate: _generate),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  final String url;
  final VoidCallback onRegenerate;

  const _ResultView({required this.url, required this.onRegenerate});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AspectRatio(
            aspectRatio: 1,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined, size: 48)),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: () => Share.shareUri(Uri.parse(url)),
              icon: const Icon(Icons.share, size: 18),
              label: const Text('Share'),
            ),
            DownloadButton(url: url, fileName: 'image_${DateTime.now().millisecondsSinceEpoch}.png'),
            TextButton.icon(
              onPressed: onRegenerate,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ],
    );
  }
}
