import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_providers.dart';
import '../../widgets/app_icon.dart';

/// §8, §9: shown when a free-tier limit is hit mid-action, with the
/// benefits list and an "Upgrade — $4.99/mo" CTA.
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key});

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  ProductDetails? _product;
  bool _isLoading = true;
  bool _isPurchasing = false;
  String? _status;

  static const _benefits = [
    'Unlimited captions, images, audio, and video every day',
    'No ads, no watermark, HD/4K output',
    'Full-length videos and premium neural voices',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    ref
        .read(subscriptionServiceProvider)
        .listenForPurchaseUpdates(
          onPending: () => _setStatus('Purchase pending…'),
          onActivated: () {
            if (mounted) Navigator.of(context).pop();
          },
          onError: (message) => _setStatus(message, purchasing: false),
        );
  }

  void _setStatus(String status, {bool? purchasing}) {
    if (!mounted) return;
    setState(() {
      _status = status;
      _isPurchasing = purchasing ?? _isPurchasing;
    });
  }

  Future<void> _load() async {
    ProductDetails? product;
    try {
      product = await ref.read(subscriptionServiceProvider).fetchPremiumProduct();
    } catch (_) {
      // Billing unavailable (no Play Store on the device) — shown as unavailable.
    }
    if (!mounted) return;
    setState(() {
      _product = product;
      _isLoading = false;
    });
  }

  Future<void> _upgrade() async {
    if (_product == null) return;
    setState(() {
      _isPurchasing = true;
      _status = null;
    });
    try {
      await ref.read(subscriptionServiceProvider).buyPremium(_product!);
    } catch (_) {
      _setStatus('Couldn\'t start the purchase — try again.', purchasing: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // §11: a purchase must be tied to a permanent account, not a guest uid.
    final isGuest = ref.watch(userModelProvider).value?.isGuest ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Go Premium')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - AppSpacing.xl * 2),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppIcon('icon_crown', size: 48, color: AppColors.coral),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Unlock everything', style: Theme.of(context).textTheme.displaySmall),
                    const SizedBox(height: AppSpacing.sm),
                    Text('One subscription, every tool, no limits.', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.xl),
                    ..._benefits.map(
                      (benefit) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle, color: AppColors.success, size: 20),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: Text(benefit, style: Theme.of(context).textTheme.bodyLarge)),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (_status != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Text(_status!, textAlign: TextAlign.center),
                      ),
                    if (isGuest)
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.signup),
                        child: const Text('Create an account to upgrade'),
                      )
                    else
                      ElevatedButton(
                        onPressed: (_isLoading || _isPurchasing || _product == null) ? null : _upgrade,
                        child: _isPurchasing
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(_product == null ? 'Unavailable right now' : 'Upgrade — ${_product!.price}/mo'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
