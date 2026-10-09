import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/service_providers.dart';
import 'app_icon.dart';

/// Download action for a generated file: fetch → system save dialog, with
/// a progress state and a snackbar for the outcome.
class DownloadButton extends ConsumerStatefulWidget {
  final String url;
  final String fileName;

  const DownloadButton({super.key, required this.url, required this.fileName});

  @override
  ConsumerState<DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends ConsumerState<DownloadButton> {
  bool _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      final saved = await ref.read(downloadServiceProvider).saveFromUrl(url: widget.url, fileName: widget.fileName);
      if (saved) message = 'Saved to your device';
    } catch (_) {
      message = 'Couldn\'t download — check your connection and try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: _busy ? null : _download,
      icon: _busy
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const AppIcon('icon_download', size: 18),
      label: const Text('Download'),
    );
  }
}
