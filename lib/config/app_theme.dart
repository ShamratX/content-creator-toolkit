import 'package:flutter/material.dart';

/// Design tokens for Content Creator Toolkit. A creator-tool palette —
/// warm coral accent against deep ink, not the default Material
/// purple/indigo — used everywhere via [Theme.of(context)] / [AppSpacing] /
/// [AppRadius] instead of inline magic numbers (§5).
class AppColors {
  AppColors._();

  static const coral = Color(0xFFFF5A36);
  static const coralDark = Color(0xFFE2451F);
  static const teal = Color(0xFF0E7C86);

  static const inkLight = Color(0xFF14151A);
  static const inkDark = Color(0xFFF4F3F1);

  static const surfaceLight = Color(0xFFFBFAF8);
  static const surfaceDark = Color(0xFF1A1B20);
  static const cardLight = Color(0xFFFFFFFF);
  static const cardDark = Color(0xFF24252C);

  static const subtleLight = Color(0xFF6B6D76);
  static const subtleDark = Color(0xFFAAACB5);

  static const borderLight = Color(0xFFE7E4DE);
  static const borderDark = Color(0xFF34353E);

  static const error = Color(0xFFD64545);
  static const success = Color(0xFF1E9E6A);
}

class AppSpacing {
  AppSpacing._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 48.0;
}

class AppRadius {
  AppRadius._();
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
}

class AppTypeScale {
  AppTypeScale._();
  static const display = 28.0;
  static const title = 22.0;
  static const body = 17.0;
  static const label = 15.0;
  static const caption = 13.0;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final ink = isDark ? AppColors.inkDark : AppColors.inkLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final card = isDark ? AppColors.cardDark : AppColors.cardLight;
    final subtle = isDark ? AppColors.subtleDark : AppColors.subtleLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.coral,
      onPrimary: Colors.white,
      secondary: AppColors.teal,
      onSecondary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      surface: card,
      onSurface: ink,
    );

    final textTheme = TextTheme(
      displaySmall: TextStyle(fontSize: AppTypeScale.display, fontWeight: FontWeight.w700, color: ink, height: 1.2),
      titleLarge: TextStyle(fontSize: AppTypeScale.title, fontWeight: FontWeight.w600, color: ink, height: 1.25),
      bodyLarge: TextStyle(fontSize: AppTypeScale.body, fontWeight: FontWeight.w400, color: ink, height: 1.4),
      labelLarge: TextStyle(fontSize: AppTypeScale.label, fontWeight: FontWeight.w500, color: ink, height: 1.3),
      bodySmall: TextStyle(fontSize: AppTypeScale.caption, fontWeight: FontWeight.w400, color: subtle, height: 1.3),
    );

    return ThemeData(
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      textTheme: textTheme,
      fontFamily: 'Roboto',
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: border),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.coral,
          foregroundColor: Colors.white,
          disabledBackgroundColor: border,
          disabledForegroundColor: subtle,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: BorderSide(color: border),
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.coral)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.coral, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: AppColors.coral.withValues(alpha: 0.14),
        labelStyle: textTheme.labelLarge,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: card,
        selectedItemColor: AppColors.coral,
        unselectedItemColor: subtle,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: _FadeSlidePageTransitionsBuilder(),
        },
      ),
      useMaterial3: true,
    );
  }
}

/// A subtle fade+slide transition (§5) instead of the Material default.
class _FadeSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}
