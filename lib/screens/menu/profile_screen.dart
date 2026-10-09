import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_providers.dart';
import '../../widgets/app_icon.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This permanently deletes your profile, usage history, and everything you\'ve generated. This can\'t be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(functionsServiceProvider).deleteAccount();
      await ref.read(authServiceProvider).signOut();
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Something went wrong deleting your account — try again.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: AppColors.coral.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: const Center(child: AppIcon('icon_profile', size: 32, color: AppColors.coral)),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              user?.displayName.isNotEmpty == true ? user!.displayName : 'Guest',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (user?.email.isNotEmpty == true)
            Center(child: Text(user!.email, style: Theme.of(context).textTheme.bodySmall)),
          const SizedBox(height: AppSpacing.xxl),
          _InfoRow(label: 'Member since', value: user == null ? '—' : DateFormat.yMMMd().format(user.createdAt)),
          _InfoRow(label: 'Account type', value: user?.isGuest == true ? 'Guest' : 'Registered'),
          const SizedBox(height: AppSpacing.xxl),
          OutlinedButton(
            onPressed: () async {
              await ref.read(authServiceProvider).signOut();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
              }
            },
            child: const Text('Sign out'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () => _confirmDeleteAccount(context, ref),
            child: const Text('Delete account', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}
