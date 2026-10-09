import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../config/app_theme.dart';

/// Custom illustration + specific copy for an empty list (§5) — never a
/// generic gray box with "No data."
class EmptyStateView extends StatelessWidget {
  final String title;
  final String message;
  final String illustration;
  final Widget? action;

  const EmptyStateView({
    super.key,
    required this.title,
    required this.message,
    this.illustration = 'empty_state',
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final subtle = Theme.of(context).textTheme.bodySmall?.color;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/illustrations/$illustration.svg', width: 120, height: 120),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              style: TextStyle(color: subtle, fontSize: AppTypeScale.body),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[const SizedBox(height: AppSpacing.xl), action!],
          ],
        ),
      ),
    );
  }
}

/// Same shape as [EmptyStateView] but for a failed generation (§5, §11) —
/// swaps in the error illustration and a Retry action.
class ErrorStateView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorStateView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyStateView(
      title: 'Something went wrong',
      message: message,
      illustration: 'error_state',
      action: ElevatedButton(onPressed: onRetry, child: const Text('Try again')),
    );
  }
}
