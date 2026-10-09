import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../providers/service_providers.dart';
import '../../widgets/app_icon.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    } catch (e) {
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _friendlyError(Object e) {
    final text = e.toString();
    if (text.contains('user-not-found') || text.contains('wrong-password') || text.contains('invalid-credential')) {
      return 'Email or password doesn\'t match an account.';
    }
    return 'Something went wrong signing you in — try again.';
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.read(authServiceProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xxl),
              SvgPicture.asset('assets/icons/logo_mark.svg', width: 48, height: 48),
              const SizedBox(height: AppSpacing.lg),
              Text('Welcome back', style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sign in to pick up your captions, videos, images, and audio right where you left off.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: AppTypeScale.caption),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                onPressed: _isSubmitting
                    ? null
                    : () => _run(() => auth.signInWithEmail(_emailController.text.trim(), _passwordController.text)),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Sign in'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _isSubmitting ? null : () => _run(auth.signInWithGoogle),
                icon: const AppIcon('icon_profile', size: 18),
                label: const Text('Continue with Google'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: _isSubmitting ? null : () => _run(auth.signInAsGuest),
                child: const Text('Continue as Guest'),
              ),
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: TextButton(
                  onPressed: _isSubmitting ? null : () => Navigator.of(context).pushNamed(AppRoutes.signup),
                  child: const Text('New here? Create an account'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
