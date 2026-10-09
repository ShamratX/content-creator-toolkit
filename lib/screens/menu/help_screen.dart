import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faqs = [
    (
      'Why didn\'t my caption/image/video cost a credit when it failed?',
      'A failed generation never uses up one of your daily credits — only a completed one does.',
    ),
    (
      'When do my daily limits reset?',
      'At midnight UTC. You can see the exact countdown on the limit banner when you hit it.',
    ),
    (
      'What happens to my content if I cancel Premium?',
      'Everything you\'ve already generated stays in your Library. New generations go back to the free daily limits.',
    ),
    (
      'Is my uploaded photo used for anything else?',
      'No — it\'s only used to generate your requested image and is stored privately under your account.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          for (final faq in _faqs)
            ExpansionTile(
              title: Text(faq.$1, style: Theme.of(context).textTheme.labelLarge),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                  child: Align(alignment: Alignment.centerLeft, child: Text(faq.$2)),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.xl),
          OutlinedButton(
            onPressed: () => launchUrl(Uri.parse('mailto:support@contentcreatortoolkit.app?subject=Help')),
            child: const Text('Contact support'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(
                'https://play.google.com/store/apps/details?id=com.contentcreatortoolkit.content_creator_toolkit',
              ),
            ),
            child: const Text('Rate this app'),
          ),
        ],
      ),
    );
  }
}
