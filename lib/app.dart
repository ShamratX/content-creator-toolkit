import 'package:flutter/material.dart';

import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/home/home_shell.dart';
import 'screens/menu/help_screen.dart';
import 'screens/menu/library_screen.dart';
import 'screens/menu/profile_screen.dart';
import 'screens/menu/settings_screen.dart';
import 'screens/menu/subscription_screen.dart';
import 'screens/paywall/paywall_screen.dart';
import 'screens/splash/splash_screen.dart';

class ContentCreatorToolkitApp extends StatelessWidget {
  const ContentCreatorToolkitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Content Creator Toolkit',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      initialRoute: AppRoutes.splash,
      routes: {
        AppRoutes.splash: (_) => const SplashScreen(),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.signup: (_) => const SignupScreen(),
        AppRoutes.home: (_) => const HomeShell(),
        AppRoutes.paywall: (_) => const PaywallScreen(),
        AppRoutes.profile: (_) => const ProfileScreen(),
        AppRoutes.subscription: (_) => const SubscriptionScreen(),
        AppRoutes.settings: (_) => const SettingsScreen(),
        AppRoutes.library: (_) => const LibraryScreen(),
        AppRoutes.help: (_) => const HelpScreen(),
      },
    );
  }
}
