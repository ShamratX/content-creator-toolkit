import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/app_theme.dart';

final _notificationsPrefProvider = StateProvider<bool>((ref) => true);
final _hdPrefProvider = StateProvider<bool>((ref) => true);

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _notificationsKey = 'settings.notifications_enabled';
  static const _hdKey = 'settings.prefer_hd';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    ref.read(_notificationsPrefProvider.notifier).state = prefs.getBool(_notificationsKey) ?? true;
    ref.read(_hdPrefProvider.notifier).state = prefs.getBool(_hdKey) ?? true;
  }

  Future<void> _setBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(_notificationsPrefProvider);
    final preferHd = ref.watch(_hdPrefProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Notifications'),
            subtitle: const Text('Let us know when a generation finishes'),
            value: notifications,
            onChanged: (value) {
              ref.read(_notificationsPrefProvider.notifier).state = value;
              _setBool(_notificationsKey, value);
            },
          ),
          SwitchListTile(
            title: const Text('Prefer HD output'),
            subtitle: const Text('Uses more data per generation (Premium only)'),
            value: preferHd,
            onChanged: (value) {
              ref.read(_hdPrefProvider.notifier).state = value;
              _setBool(_hdKey, value);
            },
          ),
          const Divider(height: 1),
          ListTile(
            title: const Text('Theme'),
            subtitle: const Text('Follows your device setting'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          ListTile(
            title: const Text('Language'),
            subtitle: const Text('English'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const Divider(height: 1),
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Text(
              'Content Creator Toolkit v1.0.0',
              style: TextStyle(color: AppColors.subtleLight, fontSize: AppTypeScale.caption),
            ),
          ),
        ],
      ),
    );
  }
}
