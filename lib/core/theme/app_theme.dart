// lib/core/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'haptic_splash_factory.dart';

class AppTheme {
  AppTheme._();

  // Green accent in both modes now — deeper (#059669) on light surfaces,
  // brighter (#34D399) on dark ones, so it doesn't read muddy against the
  // near-black base. (This also fixed dark mode's onSurface/onSurfaceVariant
  // reading cream/beige — those are derived from the seed's hue even when
  // surface/container/outline are hex-overridden, so a warm gold seed was
  // quietly warming the text colors despite the background never being
  // gold-tinted.)
  static const _accentLight = Color(0xFF059669);
  static const _accentDark = Color(0xFF34D399);

  static const _darkBase = Color(0xFF1D1D20);
  static const _darkSurfaceContainer = Color(0xFF26262A);
  static const _darkSurfaceContainerHigh = Color(0xFF2C2C31);
  static const _darkOutline = Color(0xFF3A3A40);

  // Fraunces Bold (a soft, modern serif) for display/headline/title roles;
  // Lato carries body and label text. Playfair Display was tried first, but
  // its hairline strokes dropped out at small sizes on lower-density
  // screens — Fraunces at w700 keeps every stroke solid. Lato only ships
  // 100/300/400/700/900, so a w500/w600 request elsewhere resolves to the
  // nearest of those.
  static TextStyle _heading(TextStyle? style) => GoogleFonts.fraunces(
    textStyle: style,
    fontWeight: FontWeight.w700,
  );

  static TextTheme _buildTextTheme(TextTheme base) {
    return GoogleFonts.latoTextTheme(base).copyWith(
      displayLarge: _heading(base.displayLarge),
      displayMedium: _heading(base.displayMedium),
      displaySmall: _heading(base.displaySmall),
      headlineLarge: _heading(base.headlineLarge),
      headlineMedium: _heading(base.headlineMedium),
      headlineSmall: _heading(base.headlineSmall),
      titleLarge: _heading(base.titleLarge),
      titleMedium: _heading(base.titleMedium),
    );
  }

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _accentLight,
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
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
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
          seedColor: _accentDark,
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
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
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
