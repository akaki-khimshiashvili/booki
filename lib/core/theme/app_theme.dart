// lib/core/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'haptic_splash_factory.dart';

class AppTheme {
  AppTheme._();

  static const _accent = Color(0xFFE0A94A);

  static const _darkBase = Color(0xFF1D1D20);
  static const _darkSurfaceContainer = Color(0xFF26262A);
  static const _darkSurfaceContainerHigh = Color(0xFF2C2C31);
  static const _darkOutline = Color(0xFF3A3A40);

  static TextTheme _buildTextTheme(TextTheme base) {
    return GoogleFonts.interTextTheme(base).copyWith(
      titleLarge: GoogleFonts.plusJakartaSans(
        textStyle: base.titleLarge,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        textStyle: base.titleMedium,
        fontWeight: FontWeight.w600,
      ),
      headlineSmall: GoogleFonts.plusJakartaSans(
        textStyle: base.headlineSmall,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _accent,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      splashFactory: const HapticInkSplashFactory(),
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme: _buildTextTheme(ThemeData.light().textTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static ThemeData get dark {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
        ).copyWith(
          surface: _darkBase,
          surfaceContainerLowest: _darkBase,
          surfaceContainerLow: _darkSurfaceContainer,
          surfaceContainer: _darkSurfaceContainer,
          surfaceContainerHigh: _darkSurfaceContainerHigh,
          surfaceContainerHighest: _darkSurfaceContainerHigh,
          outline: _darkOutline,
          outlineVariant: _darkOutline,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      splashFactory: const HapticInkSplashFactory(),
      scaffoldBackgroundColor: _darkBase,
      textTheme: _buildTextTheme(ThemeData.dark().textTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: _darkBase,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _darkSurfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerColor: _darkOutline,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: _darkSurfaceContainer,
      ),
      popupMenuTheme: PopupMenuThemeData(color: _darkSurfaceContainerHigh),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _darkSurfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _darkOutline),
        ),
      ),
    );
  }
}
