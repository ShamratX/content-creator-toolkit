import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// §11: "Daily limit reached — resets in Xh Ym" + a link to the paywall,
/// shown inline above the (disabled) Generate button.
class LimitReachedBanner extends StatelessWidget {
  final VoidCallback onUpgradePressed;

  const LimitReachedBanner({super.key, required this.onUpgradePressed});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    final resetAt = DateTime.utc(now.year, now.month, now.day).add(const Duration(days: 1));
    final remaining = resetAt.difference(now);
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes % 60;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.coral.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.coral.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Daily limit reached — resets in ${hours}h ${minutes}m',
              style: const TextStyle(fontSize: AppTypeScale.label, fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(onPressed: onUpgradePressed, child: const Text('Upgrade')),
        ],
      ),
    );
  }
}
