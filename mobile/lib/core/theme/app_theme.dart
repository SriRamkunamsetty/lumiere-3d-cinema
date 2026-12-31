import 'package:flutter/material.dart';

/// Lumiere Luxury Cinema Design System Tokens (Dark & Light Modes).
class AppColors {
  const AppColors._();

  // Dark Mode — Obsidian, Velvet Burgundy & Champagne Gold
  static const Color obsidian = Color(0xFF09080C);
  static const Color charcoal = Color(0xFF121017);
  static const Color surface = Color(0xFF191621);
  static const Color surfaceElevated = Color(0xFF221E2C);
  static const Color hairline = Color(0xFF2F2A3B);

  // Light Mode — Warm Alabaster, Pearl & Antique Gold
  static const Color ivory = Color(0xFFF6F3EE);
  static const Color pearl = Color(0xFFFFFFFF);
  static const Color alabasterSurface = Color(0xFFEDE8DF);
  static const Color lightHairline = Color(0xFFDCD5C9);
  static const Color lightTextPrimary = Color(0xFF18151D);
  static const Color lightTextSecondary = Color(0xFF5D5666);

  // Brand Accents
  static const Color burgundy = Color(0xFF7B1D2E);
  static const Color burgundyBright = Color(0xFFA62A40);
  static const Color gold = Color(0xFFD4AF66);
  static const Color goldDark = Color(0xFF9F7A2F);
  static const Color goldMuted = Color(0xFF9E824D);

  static const Color textPrimary = Color(0xFFF5F2EC);
  static const Color textSecondary = Color(0xFFB5AEBD);
  static const Color textTertiary = Color(0xFF7C7487);

  // Semantic seat states
  static const Color seatAvailable = Color(0xFF2D9B64);
  static const Color seatSelected = Color(0xFF2C8CFF);
  static const Color seatHeld = Color(0xFFD99226);
  static const Color seatBooked = Color(0xFFB32F3B);
  static const Color seatUnavailable = Color(0xFF4A4D55);

  static const Color success = Color(0xFF2D9B64);
  static const Color warning = Color(0xFFD99226);
  static const Color error = Color(0xFFD14B56);
}

class AppSpacing {
  const AppSpacing._();
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

class AppRadii {
  const AppRadii._();
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
  static const double pill = 999;
}

class AppTheme {
  const AppTheme._();

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.obsidian,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.gold,
        onPrimary: AppColors.obsidian,
        secondary: AppColors.burgundy,
        onSecondary: AppColors.textPrimary,
        surface: AppColors.charcoal,
        onSurface: AppColors.textPrimary,
        outline: AppColors.hairline,
        error: AppColors.error,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.textPrimary,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ).copyWith(
        headlineSmall: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        titleMedium: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textSecondary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: const BorderSide(color: AppColors.hairline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.textTertiary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.3),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.burgundy,
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.6),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.gold,
          minimumSize: const Size.fromHeight(48),
          side: BorderSide(color: AppColors.gold.withValues(alpha: 0.55)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: const TextStyle(color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          side: const BorderSide(color: AppColors.goldMuted),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.ivory,
      colorScheme: const ColorScheme.light(
        primary: AppColors.burgundy,
        onPrimary: Colors.white,
        secondary: AppColors.goldDark,
        onSecondary: Colors.white,
        surface: AppColors.pearl,
        onSurface: AppColors.lightTextPrimary,
        outline: AppColors.lightHairline,
        error: AppColors.error,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.lightTextPrimary,
        titleTextStyle: TextStyle(
          color: AppColors.lightTextPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.lightTextPrimary,
        displayColor: AppColors.lightTextPrimary,
      ).copyWith(
        headlineSmall: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.lightTextPrimary),
        titleMedium: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.lightTextPrimary),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.lightTextSecondary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.pearl,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: const BorderSide(color: AppColors.lightHairline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.pearl,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.lightTextSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.lightHairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.lightHairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.burgundy, width: 1.3),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.burgundy,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.6),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.burgundy,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: AppColors.burgundy),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.lightTextPrimary,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.sm)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

extension LumiereContextTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardBg => isDark ? AppColors.surface : AppColors.pearl;
  Color get elevBg => isDark ? AppColors.surfaceElevated : AppColors.alabasterSurface;
  Color get borderCol => isDark ? AppColors.hairline : AppColors.lightHairline;
  Color get accentGold => isDark ? AppColors.gold : AppColors.goldDark;
  Color get mutedText => isDark ? AppColors.textSecondary : AppColors.lightTextSecondary;
}
