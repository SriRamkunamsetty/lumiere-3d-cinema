import 'package:flutter/material.dart';

/// Clean Pure White (Light Mode) & Pure OLED Black (Dark Mode) Design System
/// Inspired by modern ultra-minimal ticketing UX (crisp typography, high contrast, zero clutter).
class AppColors {
  const AppColors._();

  // Pure Light Mode
  static const Color lightBg = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF5F5F7);
  static const Color lightBorder = Color(0xFFE6E6EB);
  static const Color lightInk = Color(0xFF0B0B0D);
  static const Color lightMuted = Color(0xFF6B6B76);

  // Pure OLED Dark Mode
  static const Color darkBg = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF111114);
  static const Color darkSurfaceElevated = Color(0xFF1A1A1F);
  static const Color darkBorder = Color(0xFF26262C);
  static const Color darkInk = Color(0xFFFFFFFF);
  static const Color darkMuted = Color(0xFF9A9AA6);

  // Accents (subtle, never flashy)
  static const Color accent = Color(0xFFE50938);       // refined cinema crimson (used sparingly!)
  static const Color hypeOrange = Color(0xFFD97706);   // "16.7k+ are hyped!" warm amber
  static const Color gold = Color(0xFFD4AF66);
  static const Color burgundy = Color(0xFF18181B);     // sleek monochrome pill CTA in dark/light

  // Legacy aliases referenced by secondary screens
  static const Color burgundyBright = accent;
  static const Color goldMuted = Color(0xFF9E824D);
  static const Color obsidian = darkBg;
  static const Color charcoal = darkSurface;
  static const Color surface = darkSurface;
  static const Color surfaceElevated = darkSurfaceElevated;
  static const Color hairline = darkBorder;
  static const Color textPrimary = darkInk;
  static const Color textSecondary = darkMuted;
  static const Color textTertiary = Color(0xFF6B6B76);

  // Semantic seat states
  static const Color seatAvailable = Color(0xFF22A06B);
  static const Color seatSelected = Color(0xFF2563EB);
  static const Color seatHeld = Color(0xFFD97706);
  static const Color seatBooked = Color(0xFFDC2626);
  static const Color seatUnavailable = Color(0xFF52525B);
  static const Color success = Color(0xFF22A06B);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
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

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBg,
      canvasColor: AppColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: AppColors.lightInk,
        onPrimary: Colors.white,
        secondary: AppColors.accent,
        onSecondary: Colors.white,
        surface: AppColors.lightBg,
        onSurface: AppColors.lightInk,
        outline: AppColors.lightBorder,
        error: AppColors.error,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.lightInk,
        iconTheme: IconThemeData(color: AppColors.lightInk),
        titleTextStyle: TextStyle(color: AppColors.lightInk, fontSize: 18, fontWeight: FontWeight.w700),
      ),
      textTheme: base.textTheme.apply(bodyColor: AppColors.lightInk, displayColor: AppColors.lightInk).copyWith(
        headlineSmall: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.lightInk, letterSpacing: -0.3),
        titleMedium: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.lightInk),
        bodyMedium: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.lightMuted),
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: const BorderSide(color: AppColors.lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        hintStyle: const TextStyle(color: AppColors.lightMuted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          borderSide: const BorderSide(color: AppColors.lightInk, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.lightInk,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.pill)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.lightInk,
          minimumSize: const Size.fromHeight(44),
          side: const BorderSide(color: AppColors.lightBorder, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.pill)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBg,
      canvasColor: AppColors.darkBg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.darkInk,
        onPrimary: AppColors.darkBg,
        secondary: AppColors.accent,
        onSecondary: Colors.white,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkInk,
        outline: AppColors.darkBorder,
        error: AppColors.error,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.darkInk,
        iconTheme: IconThemeData(color: AppColors.darkInk),
        titleTextStyle: TextStyle(color: AppColors.darkInk, fontSize: 18, fontWeight: FontWeight.w700),
      ),
      textTheme: base.textTheme.apply(bodyColor: AppColors.darkInk, displayColor: AppColors.darkInk).copyWith(
        headlineSmall: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.darkInk, letterSpacing: -0.3),
        titleMedium: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.darkInk),
        bodyMedium: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.darkMuted),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        hintStyle: const TextStyle(color: AppColors.darkMuted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          borderSide: const BorderSide(color: AppColors.darkInk, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkInk,
          foregroundColor: AppColors.darkBg,
          minimumSize: const Size.fromHeight(50),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.pill)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkInk,
          minimumSize: const Size.fromHeight(44),
          side: const BorderSide(color: AppColors.darkBorder, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.pill)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

extension LumiereContextTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bg => isDark ? AppColors.darkBg : AppColors.lightBg;
  Color get cardBg => isDark ? AppColors.darkSurface : AppColors.lightBg;
  Color get elevBg => isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurface;
  Color get borderCol => isDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get ink => isDark ? AppColors.darkInk : AppColors.lightInk;
  Color get accentGold => isDark ? AppColors.darkInk : AppColors.lightInk;
  Color get mutedText => isDark ? AppColors.darkMuted : AppColors.lightMuted;
}
