import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_theme.dart';
import '../../models/generated_content_model.dart';
import '../../models/usage_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_providers.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/empty_state_view.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  ToolKind? _filter;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(label: 'All', selected: _filter == null, onTap: () => setState(() => _filter = null)),
                  for (final tool in ToolKind.values)
                    _FilterChip(
                      label: switch (tool) {
                        ToolKind.caption => 'Captions',
                        ToolKind.video => 'Video',
                        ToolKind.image => 'Image',
                        ToolKind.tts => 'Audio',
                      },
                      selected: _filter == tool,
                      onTap: () => setState(() => _filter = tool),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: user == null
                ? const SizedBox.shrink()
                : StreamBuilder<List<GeneratedContentItem>>(
                    stream: ref.read(firestoreServiceProvider).watchLibrary(user.uid, filter: _filter),
                    builder: (context, snapshot) {
                      final items = snapshot.data ?? [];
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (items.isEmpty) {
                        return const EmptyStateView(
                          title: 'Nothing here yet',
                          message: 'Generations you save from any tool will show up here.',
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: items.length,
                        itemBuilder: (context, index) => _LibraryTile(item: items[index], uid: user.uid),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }
}

class _LibraryTile extends ConsumerWidget {
  final GeneratedContentItem item;
  final String uid;

  const _LibraryTile({required this.item, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: ListTile(
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        leading: item.outputType == OutputType.image
            ? ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: CachedNetworkImage(imageUrl: item.outputUrl, width: 48, height: 48, fit: BoxFit.cover),
              )
            : AppIcon(switch (item.outputType) {
                OutputType.video => 'tab_video',
                OutputType.audio => 'tab_audio',
                _ => 'tab_captions',
              }),
        title: Text(
          item.inputPrompt.isEmpty ? item.tool : item.inputPrompt,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(DateFormat.yMMMd().add_jm().format(item.createdAt)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const AppIcon('icon_share', size: 18),
              onPressed: () => Share.shareUri(Uri.parse(item.outputUrl)),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => ref.read(firestoreServiceProvider).deleteLibraryItem(uid, item.id),
            ),
          ],
        ),
      ),
    );
  }
}
