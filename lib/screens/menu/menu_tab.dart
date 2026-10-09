import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_icon.dart';

class MenuTab extends ConsumerWidget {
  const MenuTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Menu')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: [
          ListTile(
            leading: const AppIcon('icon_profile', size: 26),
            title: Text(user?.displayName.isNotEmpty == true ? user!.displayName : 'Your profile'),
            subtitle: Text(user?.isGuest == true ? 'Guest account' : (user?.email ?? '')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.profile),
          ),
          const Divider(height: 1),
          _MenuEntry(
            icon: 'icon_crown',
            title: 'Subscription',
            subtitle: user?.isPremium == true ? 'Premium' : 'Free plan',
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.subscription),
          ),
          _MenuEntry(
            icon: 'icon_library',
            title: 'Library',
            subtitle: 'All your past generations',
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.library),
          ),
          _MenuEntry(
            icon: 'icon_settings',
            title: 'Settings',
            subtitle: 'Notifications, quality, theme',
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.settings),
          ),
          _MenuEntry(
            icon: 'icon_help',
            title: 'Help',
            subtitle: 'FAQ and contact support',
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.help),
          ),
        ],
      ),
    );
  }
}

class _MenuEntry extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuEntry({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: AppIcon(icon, size: 26),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
